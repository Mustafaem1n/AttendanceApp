"""Veritabanı bütünlüğü ve bakım: CHECK kısıtları, migration veri düzeltmesi, günlük temizlik."""

import asyncio
import uuid
from datetime import UTC, datetime, timedelta
from typing import Any

import pytest
from alembic.config import Config
from sqlalchemy import func, select, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncEngine, async_sessionmaker

from alembic import command
from app.models import NotificationLog, NotificationStatus, RefreshToken, ScanAttempt, UserRole
from app.services import maintenance
from tests.conftest import BACKEND_DIR, MakeUser

NOW = datetime(2026, 10, 24, 12, 0, tzinfo=UTC)


async def _sql_fails(engine: AsyncEngine, sql: str, row_id: int, constraint: str) -> None:
    async with engine.connect() as conn:
        with pytest.raises(IntegrityError) as exc:
            await conn.execute(text(sql), {"id": row_id})
        assert constraint in str(exc.value.orig)


async def test_check_constraints(
    engine: AsyncEngine, make_user: MakeUser, sessionmaker: async_sessionmaker[Any]
) -> None:
    student = await make_user()
    teacher = await make_user(UserRole.ADMIN)

    await _sql_fails(
        engine,
        "UPDATE users SET email = 'Buyuk@Uni.edu.tr' WHERE id = :id",
        student.id,
        "ck_users_email_lowercase",
    )
    await _sql_fails(
        engine,
        "UPDATE users SET student_no = NULL WHERE id = :id",
        student.id,
        "ck_users_student_no_role",
    )
    await _sql_fails(
        engine,
        "UPDATE users SET student_no = '999' WHERE id = :id",
        teacher.id,
        "ck_users_student_no_role",
    )
    await _sql_fails(
        engine, "UPDATE users SET locale = 'de' WHERE id = :id", student.id, "ck_users_locale"
    )


async def test_session_times_check(world: Any, engine: AsyncEngine) -> None:
    session = await world.start()
    await _sql_fails(
        engine,
        "UPDATE attendance_sessions SET ends_at = started_at WHERE id = :id",
        session["id"],
        "ck_attendance_sessions_times",
    )


async def test_cleanup_removes_only_stale_rows(
    make_user: MakeUser, sessionmaker: async_sessionmaker[Any]
) -> None:
    user = await make_user()
    old = NOW - timedelta(days=401)
    recent = NOW - timedelta(days=10)
    async with sessionmaker() as db:
        db.add_all(
            [
                # süresi dolmuş → silinir
                RefreshToken(
                    jti=uuid.uuid4(), user_id=user.id, expires_at=NOW - timedelta(seconds=1)
                ),
                # iptal edilmiş ama süresi dolmamış → tekrar kullanım tespiti için kalır
                RefreshToken(
                    jti=uuid.uuid4(),
                    user_id=user.id,
                    expires_at=NOW + timedelta(days=5),
                    revoked_at=NOW - timedelta(days=1),
                ),
                ScanAttempt(student_id=user.id, result_code="OK", created_at=old),
                ScanAttempt(student_id=user.id, result_code="QR_EXPIRED", created_at=recent),
                NotificationLog(
                    user_id=user.id,
                    type="session_started",
                    payload={},
                    status=NotificationStatus.SKIPPED,
                    sent_at=old,
                ),
                NotificationLog(
                    user_id=user.id,
                    type="session_started",
                    payload={},
                    status=NotificationStatus.SENT,
                    sent_at=recent,
                ),
            ]
        )
        await db.commit()

    result = await maintenance.cleanup(sessionmaker, NOW)
    assert result == maintenance.CleanupResult(refresh_tokens=1, scan_attempts=1, notifications=1)

    async with sessionmaker() as db:
        for model in (RefreshToken, ScanAttempt, NotificationLog):
            assert await db.scalar(select(func.count()).select_from(model)) == 1

    # İkinci çalıştırma bir şey silmez
    assert await maintenance.cleanup(sessionmaker, NOW) == maintenance.CleanupResult(0, 0, 0)


async def test_migration_fixes_existing_data(engine: AsyncEngine, sessionmaker: Any) -> None:
    """Kısıtlardan önceki şemada kalmış veriler migration'da düzeltilir."""
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    await asyncio.to_thread(command.downgrade, cfg, "fe4518f45529")
    try:
        async with engine.begin() as conn:
            await conn.execute(
                text(
                    "INSERT INTO users (role, first_name, last_name, email, student_no,"
                    " password_hash, locale) VALUES"
                    " ('student', 'A', 'B', 'Karisik@Uni.edu.tr', '2026X1', 'h', 'de'),"
                    " ('admin', 'C', 'D', 'hoca@uni.edu.tr', '2026X2', 'h', 'tr')"
                )
            )
        await asyncio.to_thread(command.upgrade, cfg, "head")
        async with engine.connect() as conn:
            rows = (
                await conn.execute(text("SELECT email, student_no, locale FROM users ORDER BY id"))
            ).all()
        assert [tuple(r) for r in rows] == [
            ("karisik@uni.edu.tr", "2026X1", "tr"),
            ("hoca@uni.edu.tr", None, "tr"),
        ]

        # Düzeltilemeyen ihlal: migration açık hatayla durur
        await asyncio.to_thread(command.downgrade, cfg, "fe4518f45529")
        async with engine.begin() as conn:
            await conn.execute(
                text(
                    "INSERT INTO users (role, first_name, last_name, email, password_hash)"
                    " VALUES ('student', 'E', 'F', 'nosuz@uni.edu.tr', 'h')"
                )
            )
        with pytest.raises(RuntimeError, match="Öğrenci numarası olmayan"):
            await asyncio.to_thread(command.upgrade, cfg, "head")
        async with engine.begin() as conn:
            await conn.execute(text("DELETE FROM users WHERE email = 'nosuz@uni.edu.tr'"))
    finally:
        await asyncio.to_thread(command.upgrade, cfg, "head")

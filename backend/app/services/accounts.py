"""Hesap yönetimi: şifre sıfırlama, hesabı devre dışı bırakma, öğrenci silme (PLAN.md §13).

E-posta altyapısı olmadığından şifre, öğretmen (yalnızca kendi öğrencileri) veya super admin
tarafından sıfırlanır: sunucu geçici bir şifre üretir, bir kez gösterilir; kullanıcı
giriş yaptıktan sonra Profil'den değiştirir.

Veri saklama: öğrenci verisi süresiz tutulur; yalnızca super admin öğrenciyi (ve tüm
verisini) kalıcı olarak silebilir. Öğretmen/super admin hesapları silinmez, devre dışı bırakılır.
"""

import logging
import secrets
from datetime import UTC, datetime

from sqlalchemy import delete, func, or_, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.security import hash_password
from app.models import PushToken, RefreshToken, ScanAttempt, User, UserRole
from app.services.device_requests import visible_students

log = logging.getLogger(__name__)

# Karışan karakterler (0/o, 1/l/i) yok: sözlü/yazılı iletmesi kolay.
_ALPHABET = "abcdefghjkmnpqrstuvwxyz23456789"


def temporary_password() -> str:
    """ör. "k7mp-2xqa-9wtc" (12 karakter, ~59 bit)."""
    groups = ("".join(secrets.choice(_ALPHABET) for _ in range(4)) for _ in range(3))
    return "-".join(groups)


def _not_found() -> AppError:
    return AppError(404, "NOT_FOUND", "Kullanıcı bulunamadı")


async def _end_sessions(db: AsyncSession, user: User) -> None:
    """Tüm cihazlardaki oturumlar kapanır (access + refresh token'lar geçersiz)."""
    user.token_version += 1
    await db.execute(
        update(RefreshToken)
        .where(RefreshToken.user_id == user.id, RefreshToken.revoked_at.is_(None))
        .values(revoked_at=datetime.now(UTC))
    )


async def _managed_user(db: AsyncSession, actor: User, user_id: int) -> User:
    """Super admin: kendisi dışında herkes. Öğretmen: aktif dönemde dersine kayıtlı öğrenciler.
    Yetkisi olmayan kullanıcı yokmuş gibi davranılır (404)."""
    if user_id == actor.id:
        raise AppError(400, "CANNOT_MANAGE_SELF", "Kendi hesabın için Profil'i kullan")
    query = select(User).where(User.id == user_id).with_for_update()
    if actor.role is not UserRole.SUPER_ADMIN:
        query = query.where(User.role == UserRole.STUDENT, visible_students(actor, User.id))
    user = await db.scalar(query)
    if user is None:
        raise _not_found()
    return user


async def reset_password(db: AsyncSession, actor: User, user_id: int) -> str:
    user = await _managed_user(db, actor, user_id)
    password = temporary_password()
    user.password_hash = await hash_password(password)
    await _end_sessions(db, user)
    await db.commit()
    log.info("Şifre sıfırlandı: kullanıcı %s, işlem yapan %s", user.id, actor.id)
    return password


async def set_active(db: AsyncSession, actor: User, user_id: int, active: bool) -> User:
    """Devre dışı hesap giriş yapamaz, mevcut oturumları kapanır, bildirim almaz.
    Kayıtları (yoklama geçmişi, dersler) korunur; yeniden etkinleştirilebilir."""
    user = await _managed_user(db, actor, user_id)
    if user.is_active != active:
        user.is_active = active
        if not active:
            await _end_sessions(db, user)
            await db.execute(delete(PushToken).where(PushToken.user_id == user.id))
        await db.commit()
        log.info(
            "Hesap %s: kullanıcı %s, işlem yapan %s",
            "etkinleştirildi" if active else "devre dışı",
            user.id,
            actor.id,
        )
    return user


async def delete_student(db: AsyncSession, actor: User, user_id: int) -> None:
    """Öğrenciyi ve tüm verisini kalıcı olarak siler (geri alınamaz).

    Veritabanı CASCADE ile birlikte silinenler: yoklama kayıtları (ve düzeltme geçmişi),
    ders kayıtları, cihazlar, cihaz talepleri, oturum token'ları, push token'ları, bildirim
    kayıtları. Yabancı anahtarı olmayan okutma denemeleri burada silinir.
    """
    user = await _managed_user(db, actor, user_id)
    if not user.is_student:
        raise AppError(
            409, "ONLY_STUDENTS_DELETABLE", "Öğretmen hesapları silinmez, devre dışı bırakılır"
        )
    await db.execute(delete(ScanAttempt).where(ScanAttempt.student_id == user.id))
    # ORM delete ilişkileri yükleyip NULL'lamaya çalışır; CASCADE'i veritabanı yapsın.
    await db.execute(delete(User).where(User.id == user.id))
    await db.commit()
    log.info("Öğrenci silindi: kullanıcı %s, işlem yapan %s", user_id, actor.id)


async def search(
    db: AsyncSession, query: str | None, role: UserRole | None, limit: int = 50
) -> list[User]:
    """Ad, soyad, e-posta veya öğrenci numarasına göre (büyük/küçük harf duyarsız)."""
    stmt = select(User)
    if role is not None:
        stmt = stmt.where(User.role == role)
    if query:
        # LIKE joker karakterleri aranan metinde düz karakter sayılır.
        escaped = query.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
        pattern = f"%{escaped}%"
        full_name = func.concat(User.first_name, " ", User.last_name)
        stmt = stmt.where(
            or_(
                full_name.ilike(pattern, escape="\\"),
                User.email.ilike(pattern, escape="\\"),
                User.student_no.ilike(pattern, escape="\\"),
            )
        )
    stmt = stmt.order_by(User.last_name, User.first_name, User.id).limit(limit)
    return list(await db.scalars(stmt))

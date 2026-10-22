"""Profil: şifre ve e-posta değiştirme."""

from datetime import UTC, datetime

from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.core.rate_limit import limiter
from app.core.security import hash_password, verify_password
from app.models import Device, RefreshToken, User
from app.schemas.auth import TokenPair
from app.services.auth import issue_tokens


async def _check_current_password(user: User, password: str) -> None:
    """Yanlış şifre 400 döner (401 oturumu düşürürdü); denemeler sınırlıdır."""
    settings = get_settings()
    key = f"pwd:{user.id}"
    limiter.check(key, settings.login_limit_per_identifier, settings.rate_limit_window_seconds)
    ok, _ = await verify_password(password, user.password_hash)
    if not ok:
        limiter.record(key)
        raise AppError(400, "WRONG_PASSWORD", "Mevcut şifre hatalı")


async def change_password(
    db: AsyncSession, user: User, device: Device | None, current: str, new: str
) -> TokenPair:
    """Şifre değişince diğer tüm oturumlar kapanır; bu cihaz için yeni token'lar döner."""
    await _check_current_password(user, current)
    user.password_hash = await hash_password(new)
    user.token_version += 1
    await db.execute(
        update(RefreshToken)
        .where(RefreshToken.user_id == user.id, RefreshToken.revoked_at.is_(None))
        .values(revoked_at=datetime.now(UTC))
    )
    return await issue_tokens(db, user, device.id if device else None)


async def change_email(db: AsyncSession, user: User, current: str, email: str) -> User:
    await _check_current_password(user, current)
    if email != user.email and await db.scalar(select(User.id).where(User.email == email)):
        raise AppError(409, "EMAIL_TAKEN")
    user.email = email
    try:
        await db.commit()
    except IntegrityError as exc:  # aynı anda aynı e-posta
        await db.rollback()
        raise AppError(409, "EMAIL_TAKEN") from exc
    await db.refresh(user)
    return user

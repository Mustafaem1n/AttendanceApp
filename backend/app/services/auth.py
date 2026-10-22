from datetime import UTC, datetime

from sqlalchemy import or_, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError, forbidden, unauthorized
from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    verify_password,
)
from app.models import Device, Platform, RefreshToken, User
from app.schemas.auth import LoginRequest, TokenPair
from app.services.device_lock import bind_or_verify_device
from app.services.notify import remove_token


async def issue_tokens(db: AsyncSession, user: User, device_id: int | None) -> TokenPair:
    refresh, jti, expires_at = create_refresh_token(user.id, user.token_version, device_id)
    db.add(RefreshToken(jti=jti, user_id=user.id, device_id=device_id, expires_at=expires_at))
    await db.commit()
    return TokenPair(
        access_token=create_access_token(user.id, user.role.value, user.token_version, device_id),
        refresh_token=refresh,
    )


async def login(db: AsyncSession, body: LoginRequest) -> tuple[User, TokenPair]:
    identifier = body.identifier.lower() if "@" in body.identifier else body.identifier
    user = await db.scalar(
        select(User).where(or_(User.email == identifier, User.student_no == identifier))
    )
    # Hash süresince veritabanı bağlantısı havuza dönsün (kalabalık girişte havuz tükenmesin).
    await db.commit()
    ok, new_hash = await verify_password(body.password, user.password_hash if user else None)
    if user is None or not ok:
        raise unauthorized("INVALID_CREDENTIALS", "E-posta/öğrenci no veya şifre hatalı")
    if not user.is_active:
        raise forbidden("ACCOUNT_DISABLED")
    if new_hash:
        user.password_hash = new_hash

    device_id: int | None = None
    if user.is_student:
        if body.platform is Platform.WEB:
            raise forbidden("PLATFORM_NOT_ALLOWED", "Öğrenciler yalnızca mobil uygulamayı kullanır")
        device = await bind_or_verify_device(db, user, body)
        device_id = device.id
        # Cihaz başına tek oturum: aynı cihazdaki önceki (çıkış yapılmamış) oturumlar kapanır.
        await db.execute(
            update(RefreshToken)
            .where(RefreshToken.device_id == device_id, RefreshToken.revoked_at.is_(None))
            .values(revoked_at=datetime.now(UTC))
        )

    return user, await issue_tokens(db, user, device_id)


async def _load_valid_user(db: AsyncSession, user_id: int, token_version: int | None) -> User:
    user = await db.get(User, user_id)
    if user is None or not user.is_active:
        raise unauthorized("TOKEN_INVALID")
    if user.token_version != token_version:
        raise unauthorized("TOKEN_REVOKED")
    return user


async def verify_student_device(
    db: AsyncSession, user: User, device_id: int | None, install_id: str | None
) -> Device | None:
    """Token'daki cihaz hâlâ aktif mi ve isteği gönderen cihaz o mu?"""
    if not user.is_student:
        return None
    if device_id is None or not install_id:
        raise forbidden("DEVICE_MISMATCH")
    device = await db.get(Device, device_id)
    if (
        device is None
        or device.user_id != user.id
        or not device.is_active
        or device.install_id != install_id
    ):
        raise forbidden("DEVICE_MISMATCH")
    return device


async def refresh(db: AsyncSession, token: str, install_id: str | None) -> TokenPair:
    payload = decode_token(token, "refresh")
    stored = await db.get(RefreshToken, payload.jti, with_for_update=True)
    if stored is None or stored.user_id != payload.sub:
        raise unauthorized("TOKEN_INVALID")
    if stored.revoked_at is not None:
        # Kullanılmış refresh token tekrar geldi → çalınmış olabilir; tüm oturumları kapat.
        await db.execute(
            update(User).where(User.id == payload.sub).values(token_version=User.token_version + 1)
        )
        await db.commit()
        raise unauthorized("TOKEN_REVOKED")

    user = await _load_valid_user(db, payload.sub, payload.tv)
    await verify_student_device(db, user, payload.did, install_id)

    stored.revoked_at = datetime.now(UTC)  # rotasyon
    return await issue_tokens(db, user, payload.did)


async def logout(db: AsyncSession, user: User, token: str, fcm_token: str | None = None) -> None:
    """Yalnızca bu oturumu kapatır; cihaz bağlantısı korunur (FR-12)."""
    if fcm_token:
        await remove_token(db, user.id, fcm_token)
        await db.commit()
    try:
        payload = decode_token(token, "refresh")
    except AppError:
        return
    await db.execute(
        update(RefreshToken)
        .where(
            RefreshToken.jti == payload.jti,
            RefreshToken.user_id == user.id,
            RefreshToken.revoked_at.is_(None),
        )
        .values(revoked_at=datetime.now(UTC))
    )
    await db.commit()


async def authenticate_access(
    db: AsyncSession, token: str, install_id: str | None
) -> tuple[User, Device | None]:
    payload = decode_token(token, "access")
    user = await _load_valid_user(db, payload.sub, payload.tv)
    device = await verify_student_device(db, user, payload.did, install_id)
    return user, device

"""Öğrenci cihaz kilidi (PLAN.md §5.2).

Bir öğrenci hesabı tek aktif cihaza, bir cihaz tek öğrenci hesabına bağlıdır.
Garanti `devices` tablosundaki partial UNIQUE index'lerle veritabanı seviyesindedir;
buradaki kontroller doğru hata kodunu üretmek içindir.
"""

from datetime import UTC, datetime

from sqlalchemy import delete, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.security import create_device_request_token
from app.models import (
    Device,
    DeviceChangeRequest,
    DeviceRequestKind,
    DeviceRequestStatus,
    PushToken,
    RefreshToken,
    User,
)
from app.schemas.auth import DeviceInfo


def _device_taken() -> AppError:
    return AppError(403, "DEVICE_TAKEN", "Bu cihaz başka bir öğrenci hesabına bağlı")


async def _taken_by_other(db: AsyncSession, user_id: int, info: DeviceInfo) -> bool:
    """Cihaz (install_id veya hardware_id) başka bir öğrencide aktif mi?"""
    owner = Device.install_id == info.install_id
    if info.hardware_id:
        owner = owner | (Device.hardware_id == info.hardware_id)
    return bool(
        await db.scalar(
            select(Device.id).where(Device.is_active, Device.user_id != user_id, owner).limit(1)
        )
    )


async def has_open_session(db: AsyncSession, device_id: int) -> bool:
    """Cihazda çıkış yapılmamış (geçerli refresh token'ı olan) oturum var mı?"""
    return bool(
        await db.scalar(
            select(RefreshToken.jti)
            .where(
                RefreshToken.device_id == device_id,
                RefreshToken.revoked_at.is_(None),
                RefreshToken.expires_at > datetime.now(UTC),
            )
            .limit(1)
        )
    )


async def _use_transfer_grant(
    db: AsyncSession, user: User, active: Device, info: DeviceInfo
) -> Device | None:
    """Onaylı, kullanılmamış izin varsa yeni cihazı bağlar (tek seferlik).

    Aynı anda tek cihaz: eski cihazdan çıkış yapılmadan izin kullanılamaz.
    """
    grant = await db.scalar(
        select(DeviceChangeRequest)
        .where(
            DeviceChangeRequest.user_id == user.id,
            DeviceChangeRequest.kind == DeviceRequestKind.TRANSFER,
            DeviceChangeRequest.status == DeviceRequestStatus.APPROVED,
            DeviceChangeRequest.used_at.is_(None),
        )
        .with_for_update()
    )
    if grant is None:
        return None
    if await _taken_by_other(db, user.id, info):
        raise _device_taken()
    if await has_open_session(db, active.id):
        raise AppError(
            403, "LOGOUT_REQUIRED", "Yeni cihazdan girebilmek için önce eski cihazından çıkış yap"
        )

    now = datetime.now(UTC)
    active.is_active = False
    active.revoked_at = now
    await db.execute(delete(PushToken).where(PushToken.device_id == active.id))
    await db.flush()  # partial unique index'ler yeni cihazdan önce boşalsın
    device = Device(
        user_id=user.id,
        install_id=info.install_id,
        hardware_id=info.hardware_id,
        platform=info.platform,
        model=info.model,
    )
    db.add(device)
    grant.used_at = now
    grant.new_install_id = info.install_id
    grant.new_hardware_id = info.hardware_id
    grant.new_platform = info.platform
    grant.new_model = info.model
    user.token_version += 1  # eski cihazda kalmış olabilecek her şey geçersiz
    try:
        await db.flush()
    except IntegrityError as exc:
        await db.rollback()
        raise _device_taken() from exc
    return device


async def bind_or_verify_device(db: AsyncSession, user: User, info: DeviceInfo) -> Device:
    """Öğrencinin giriş yaptığı cihazı doğrular; ilk girişte bağlar.

    Aynı öğrencinin eşzamanlı girişleri, kullanıcı satırı kilitlenerek sıraya sokulur.
    """
    await db.execute(select(User.id).where(User.id == user.id).with_for_update())

    active = await db.scalar(select(Device).where(Device.user_id == user.id, Device.is_active))
    if active is not None:
        if active.install_id == info.install_id:
            return active
        transferred = await _use_transfer_grant(db, user, active, info)
        if transferred is not None:
            return transferred
        # Bu cihazdan gönderilmiş bekleyen bir talep varsa istemci doğrudan durumu gösterir.
        pending = await db.scalar(
            select(DeviceChangeRequest.id).where(
                DeviceChangeRequest.user_id == user.id,
                DeviceChangeRequest.status == DeviceRequestStatus.PENDING,
                DeviceChangeRequest.new_install_id == info.install_id,
            )
        )
        code, message = (
            ("DEVICE_REQUEST_PENDING", "Cihaz değişikliği talebin onay bekliyor")
            if pending
            else ("DEVICE_MISMATCH", "Hesabın başka bir cihaza bağlı")
        )
        token = create_device_request_token(user.id, info.model_dump(mode="json"))
        raise AppError(403, code, message, {"device_request_token": token})

    # İlk giriş: cihaz (install_id veya hardware_id) başka bir hesapta aktif mi?
    if await _taken_by_other(db, user.id, info):
        raise _device_taken()

    device = Device(
        user_id=user.id,
        install_id=info.install_id,
        hardware_id=info.hardware_id,
        platform=info.platform,
        model=info.model,
    )
    db.add(device)
    try:
        await db.flush()
    except IntegrityError as exc:
        # Kullanıcı satırı kilitli olduğundan çakışma yalnızca install_id üzerinde olabilir:
        # aynı cihazdan başka bir hesap aynı anda bağlandı.
        await db.rollback()
        raise _device_taken() from exc
    return device

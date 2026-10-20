"""Öğrenci cihaz kilidi (PLAN.md §5.2).

Bir öğrenci hesabı tek aktif cihaza, bir cihaz tek öğrenci hesabına bağlıdır.
Garanti `devices` tablosundaki partial UNIQUE index'lerle veritabanı seviyesindedir;
buradaki kontroller doğru hata kodunu üretmek içindir.
"""

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.security import create_device_request_token
from app.models import Device, DeviceChangeRequest, DeviceRequestStatus, User
from app.schemas.auth import DeviceInfo


def _device_taken() -> AppError:
    return AppError(403, "DEVICE_TAKEN", "Bu cihaz başka bir öğrenci hesabına bağlı")


async def bind_or_verify_device(db: AsyncSession, user: User, info: DeviceInfo) -> Device:
    """Öğrencinin giriş yaptığı cihazı doğrular; ilk girişte bağlar.

    Aynı öğrencinin eşzamanlı girişleri, kullanıcı satırı kilitlenerek sıraya sokulur.
    """
    await db.execute(select(User.id).where(User.id == user.id).with_for_update())

    active = await db.scalar(select(Device).where(Device.user_id == user.id, Device.is_active))
    if active is not None:
        if active.install_id == info.install_id:
            return active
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
    owner_filter = Device.install_id == info.install_id
    if info.hardware_id:
        owner_filter = owner_filter | (Device.hardware_id == info.hardware_id)
    if await db.scalar(select(Device.id).where(Device.is_active, owner_filter).limit(1)):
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

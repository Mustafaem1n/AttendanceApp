# Alembic autogenerate için tüm modeller burada import edilir.
from app.db.base import Base
from app.models.device import Device, DeviceChangeRequest, DeviceRequestStatus, Platform
from app.models.refresh_token import RefreshToken
from app.models.user import User, UserRole

__all__ = [
    "Base",
    "Device",
    "DeviceChangeRequest",
    "DeviceRequestStatus",
    "Platform",
    "RefreshToken",
    "User",
    "UserRole",
]

# Alembic autogenerate için tüm modeller burada import edilir.
from app.db.base import Base
from app.models.course import Course, Enrollment, ScheduleSlot, Section, Term
from app.models.device import Device, DeviceChangeRequest, DeviceRequestStatus, Platform
from app.models.refresh_token import RefreshToken
from app.models.user import User, UserRole

__all__ = [
    "Base",
    "Course",
    "Device",
    "DeviceChangeRequest",
    "DeviceRequestStatus",
    "Enrollment",
    "Platform",
    "RefreshToken",
    "ScheduleSlot",
    "Section",
    "Term",
    "User",
    "UserRole",
]

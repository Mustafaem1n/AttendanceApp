# Alembic autogenerate için tüm modeller burada import edilir.
from app.db.base import Base
from app.models.attendance import (
    AttendanceAudit,
    AttendanceRecord,
    AttendanceSession,
    AttendanceStatus,
    RecordSource,
    ScanAttempt,
    SessionStatus,
)
from app.models.course import Course, Enrollment, ScheduleSlot, Section, Term
from app.models.device import (
    Device,
    DeviceChangeRequest,
    DeviceRequestKind,
    DeviceRequestStatus,
    Platform,
)
from app.models.notification import NotificationLog, NotificationStatus, PushToken
from app.models.refresh_token import RefreshToken
from app.models.user import User, UserRole

__all__ = [
    "AttendanceAudit",
    "AttendanceRecord",
    "AttendanceSession",
    "AttendanceStatus",
    "Base",
    "Course",
    "Device",
    "DeviceChangeRequest",
    "DeviceRequestKind",
    "DeviceRequestStatus",
    "Enrollment",
    "NotificationLog",
    "NotificationStatus",
    "Platform",
    "PushToken",
    "RecordSource",
    "RefreshToken",
    "ScanAttempt",
    "ScheduleSlot",
    "Section",
    "SessionStatus",
    "Term",
    "User",
    "UserRole",
]

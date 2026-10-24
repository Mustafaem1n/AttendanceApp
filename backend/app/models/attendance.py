import enum
from datetime import datetime

from sqlalchemy import (
    BigInteger,
    CheckConstraint,
    DateTime,
    Enum,
    ForeignKey,
    Identity,
    Index,
    LargeBinary,
    String,
    UniqueConstraint,
    func,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.course import ScheduleSlot, Section
from app.models.user import User


def _enum(cls: type[enum.Enum], name: str) -> Enum:
    return Enum(cls, name=name, values_callable=lambda e: [m.value for m in e])


class SessionStatus(enum.StrEnum):
    OPEN = "open"
    CLOSED = "closed"


class AttendanceStatus(enum.StrEnum):
    PRESENT = "present"
    ABSENT = "absent"


class RecordSource(enum.StrEnum):
    QR = "qr"
    MANUAL = "manual"
    AUTO = "auto"  # oturum kapanınca "Gelmedi"


class AttendanceSession(Base):
    __tablename__ = "attendance_sessions"
    __table_args__ = (
        # Aynı şube için aynı anda tek açık yoklama (FR-54).
        Index(
            "uq_attendance_sessions_open_section",
            "section_id",
            unique=True,
            postgresql_where=text("status = 'open'"),
        ),
        Index(
            "ix_attendance_sessions_open_ends_at",
            "ends_at",
            postgresql_where=text("status = 'open'"),
        ),
        CheckConstraint("started_at < ends_at", name="times"),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    section_id: Mapped[int] = mapped_column(
        ForeignKey("sections.id", ondelete="RESTRICT"), index=True
    )
    slot_id: Mapped[int | None] = mapped_column(
        ForeignKey("schedule_slots.id", ondelete="SET NULL")
    )
    started_by: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"))
    # QR imzası için; yalnızca öğretmen istemcisine verilir.
    session_secret: Mapped[bytes] = mapped_column(LargeBinary(32))
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    ends_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    closed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    status: Mapped[SessionStatus] = mapped_column(
        _enum(SessionStatus, "session_status"),
        default=SessionStatus.OPEN,
        server_default=SessionStatus.OPEN.value,
    )

    section: Mapped[Section] = relationship()
    slot: Mapped[ScheduleSlot | None] = relationship()
    teacher: Mapped[User] = relationship()


class AttendanceRecord(Base):
    __tablename__ = "attendance_records"
    __table_args__ = (UniqueConstraint("session_id", "student_id"),)

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    session_id: Mapped[int] = mapped_column(
        ForeignKey("attendance_sessions.id", ondelete="CASCADE"), index=True
    )
    student_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    status: Mapped[AttendanceStatus] = mapped_column(_enum(AttendanceStatus, "attendance_status"))
    source: Mapped[RecordSource] = mapped_column(_enum(RecordSource, "record_source"))
    scanned_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    device_id: Mapped[int | None] = mapped_column(ForeignKey("devices.id", ondelete="SET NULL"))

    student: Mapped[User] = relationship()


class AttendanceAudit(Base):
    """Yoklama kaydının elle değiştirilme geçmişi (Faz 5)."""

    __tablename__ = "attendance_audit"

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    record_id: Mapped[int] = mapped_column(
        ForeignKey("attendance_records.id", ondelete="CASCADE"), index=True
    )
    changed_by: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"))
    old_status: Mapped[AttendanceStatus] = mapped_column(
        _enum(AttendanceStatus, "attendance_status")
    )
    new_status: Mapped[AttendanceStatus] = mapped_column(
        _enum(AttendanceStatus, "attendance_status")
    )
    changed_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class ScanAttempt(Base):
    """Her okutma denemesi (başarılı/başarısız): şüpheli deneme analizi için."""

    __tablename__ = "scan_attempts"
    # Günlük temizlik saklama süresinden eskileri siler.
    __table_args__ = (Index("ix_scan_attempts_created_at", "created_at"),)

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    session_id: Mapped[int | None] = mapped_column(BigInteger, index=True)  # QR bozuksa yok
    student_id: Mapped[int] = mapped_column(BigInteger, index=True)
    device_id: Mapped[int | None] = mapped_column(BigInteger)
    result_code: Mapped[str] = mapped_column(String(40))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

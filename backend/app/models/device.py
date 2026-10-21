import enum
from datetime import datetime

from sqlalchemy import (
    BigInteger,
    Boolean,
    DateTime,
    Enum,
    ForeignKey,
    Identity,
    Index,
    String,
    func,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.user import User


class Platform(enum.StrEnum):
    ANDROID = "android"
    IOS = "ios"
    WEB = "web"


class Device(Base):
    """Öğrencinin kilitli cihazı. Öğretmenler cihaz kilidine tabi değildir."""

    __tablename__ = "devices"
    __table_args__ = (
        # Cihaz kilidinin veritabanı garantisi: yarışta bile iki aktif bağlantı oluşamaz.
        Index("uq_devices_active_user", "user_id", unique=True, postgresql_where=text("is_active")),
        Index(
            "uq_devices_active_install",
            "install_id",
            unique=True,
            postgresql_where=text("is_active"),
        ),
        Index("ix_devices_active_hardware", "hardware_id", postgresql_where=text("is_active")),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    install_id: Mapped[str] = mapped_column(String(64))
    hardware_id: Mapped[str | None] = mapped_column(String(128))
    platform: Mapped[Platform] = mapped_column(
        Enum(Platform, name="platform", values_callable=lambda e: [m.value for m in e])
    )
    model: Mapped[str | None] = mapped_column(String(100))
    fcm_token: Mapped[str | None] = mapped_column(String(512))
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, server_default="true")
    bound_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    user: Mapped[User] = relationship(back_populates="devices")


class DeviceRequestStatus(enum.StrEnum):
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"


class DeviceRequestKind(enum.StrEnum):
    # Öğrenci yeni cihazdan giriş yapamayınca (DEVICE_MISMATCH) gönderir; onayda cihaz değişir.
    NEW_DEVICE = "new_device"
    # Öğrenci mevcut cihazından önceden ister; onayda tek seferlik "başka cihazdan giriş"
    # izni doğar. İzin, eski cihazdan çıkış yapıldıktan sonra yeni cihazdaki ilk girişte
    # kullanılır (aynı anda tek cihaz kuralı korunur).
    TRANSFER = "transfer"


class DeviceChangeRequest(Base):
    __tablename__ = "device_change_requests"
    __table_args__ = (
        # Öğrenci başına en fazla bir bekleyen talep.
        Index(
            "uq_device_change_requests_pending_user",
            "user_id",
            unique=True,
            postgresql_where=text("status = 'pending'"),
        ),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    kind: Mapped[DeviceRequestKind] = mapped_column(
        Enum(
            DeviceRequestKind,
            name="device_request_kind",
            values_callable=lambda e: [m.value for m in e],
        ),
        default=DeviceRequestKind.NEW_DEVICE,
        server_default=DeviceRequestKind.NEW_DEVICE.value,
    )
    # TRANSFER talebinde yeni cihaz izin kullanılınca doldurulur.
    new_install_id: Mapped[str | None] = mapped_column(String(64))
    new_hardware_id: Mapped[str | None] = mapped_column(String(128))
    new_platform: Mapped[Platform | None] = mapped_column(
        Enum(
            Platform,
            name="platform",
            values_callable=lambda e: [m.value for m in e],
            create_type=False,
        )
    )
    new_model: Mapped[str | None] = mapped_column(String(100))
    new_fcm_token: Mapped[str | None] = mapped_column(String(512))
    message: Mapped[str] = mapped_column(String(300))
    status: Mapped[DeviceRequestStatus] = mapped_column(
        Enum(
            DeviceRequestStatus,
            name="device_request_status",
            values_callable=lambda e: [m.value for m in e],
        ),
        default=DeviceRequestStatus.PENDING,
        server_default=DeviceRequestStatus.PENDING.value,
    )
    decided_by: Mapped[int | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    decided_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # TRANSFER izninin kullanıldığı an (tek seferlik).
    used_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

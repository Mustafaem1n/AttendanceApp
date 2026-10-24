import enum
from datetime import datetime
from typing import Any

from sqlalchemy import (
    BigInteger,
    CheckConstraint,
    DateTime,
    Enum,
    ForeignKey,
    Identity,
    Index,
    String,
    Text,
    func,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.device import Platform


class PushToken(Base):
    """FCM hedefi: uygulama örneğinin Firebase kurulum kimliği (FID, `onRegistered`).
    Tüm roller için (öğretmenlerin `devices` kaydı yoktur).

    Öğrencide bağlı cihaza işaret eder; cihaz değişince eski cihazın token'ları silinir.
    """

    __tablename__ = "push_tokens"
    __table_args__ = (CheckConstraint("locale IN ('tr', 'en')", name="locale"),)

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    token: Mapped[str] = mapped_column(Text, unique=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    device_id: Mapped[int | None] = mapped_column(
        ForeignKey("devices.id", ondelete="CASCADE"), index=True
    )
    platform: Mapped[Platform] = mapped_column(
        Enum(
            Platform,
            name="platform",
            values_callable=lambda e: [m.value for m in e],
            create_type=False,
        )
    )
    locale: Mapped[str] = mapped_column(String(5), default="tr", server_default="tr")
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )


class NotificationStatus(enum.StrEnum):
    SENT = "sent"
    FAILED = "failed"
    SKIPPED = "skipped"  # Firebase yapılandırılmamış veya kullanıcının token'ı yok


class NotificationLog(Base):
    __tablename__ = "notifications_log"
    # Günlük temizlik saklama süresinden eskileri siler.
    __table_args__ = (Index("ix_notifications_log_sent_at", "sent_at"),)

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    type: Mapped[str] = mapped_column(String(40))
    payload: Mapped[dict[str, Any]] = mapped_column(JSONB)
    status: Mapped[NotificationStatus] = mapped_column(
        Enum(
            NotificationStatus,
            name="notification_status",
            values_callable=lambda e: [m.value for m in e],
        )
    )
    sent_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

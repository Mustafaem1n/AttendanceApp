"""Günlük veritabanı bakımı: zamanla şişen kayıtların temizliği.

- refresh_tokens: süresi dolanlar (iptal edilmiş ama süresi dolmamışlar, çalınan token'ın
  tekrar kullanımını yakalamak için tutulur — bkz. services/auth.refresh).
- scan_attempts, notifications_log: saklama süresinden (LOG_RETENTION_DAYS) eskiler.

Yoklama kayıtları, denetim izi ve cihaz geçmişi silinmez.
"""

import logging
from dataclasses import dataclass
from datetime import datetime, timedelta

from sqlalchemy import delete
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.config import get_settings
from app.models import NotificationLog, RefreshToken, ScanAttempt

log = logging.getLogger(__name__)


@dataclass(frozen=True, slots=True)
class CleanupResult:
    refresh_tokens: int
    scan_attempts: int
    notifications: int


async def cleanup(factory: async_sessionmaker[AsyncSession], now: datetime) -> CleanupResult:
    cutoff = now - timedelta(days=get_settings().log_retention_days)
    async with factory() as db:
        tokens = await db.execute(delete(RefreshToken).where(RefreshToken.expires_at < now))
        scans = await db.execute(delete(ScanAttempt).where(ScanAttempt.created_at < cutoff))
        notes = await db.execute(delete(NotificationLog).where(NotificationLog.sent_at < cutoff))
        await db.commit()
    result = CleanupResult(tokens.rowcount, scans.rowcount, notes.rowcount)  # type: ignore[attr-defined]
    if any((result.refresh_tokens, result.scan_attempts, result.notifications)):
        log.info(
            "Veritabanı temizliği: %d refresh token, %d okutma denemesi, %d bildirim kaydı",
            result.refresh_tokens,
            result.scan_attempts,
            result.notifications,
        )
    return result

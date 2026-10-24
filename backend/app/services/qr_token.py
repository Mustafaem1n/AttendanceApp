"""Dönen QR içeriği (PLAN.md §5.1, TOTP benzeri).

Öğretmen istemcisi QR'ı sunucuya sormadan yerelde üretir:

    period = floor(unix_time / 5)
    sig    = HMAC_SHA256(session_secret, f"{session_id}:{period}")[:16]
    QR     = "YKL1|{session_id}|{period}|{base64url(sig)}"

Sunucu, mevcut periyodu veya yeni periyodun ilk 1 saniyesinde bir önceki periyodu kabul eder
(ağ gecikmesi ve okutma anında QR'ın değişmesi için).
Flutter tarafındaki karşılığı: app/lib/features/attendance/qr_token.dart
"""

import base64
import hashlib
import hmac
from dataclasses import dataclass

from app.core.errors import AppError

PREFIX = "YKL1"
PERIOD_SECONDS = 5
TOLERANCE_SECONDS = 1
_SIG_BYTES = 16


@dataclass(frozen=True, slots=True)
class QrPayload:
    session_id: int
    period: int
    signature: str


def period_at(unix_time: float) -> int:
    return int(unix_time // PERIOD_SECONDS)


def sign(secret: bytes, session_id: int, period: int) -> str:
    digest = hmac.new(secret, f"{session_id}:{period}".encode(), hashlib.sha256).digest()
    return base64.urlsafe_b64encode(digest[:_SIG_BYTES]).rstrip(b"=").decode()


def build(secret: bytes, session_id: int, unix_time: float) -> str:
    period = period_at(unix_time)
    return f"{PREFIX}|{session_id}|{period}|{sign(secret, session_id, period)}"


def _invalid() -> AppError:
    return AppError(400, "QR_INVALID", "Geçersiz QR kodu")


def parse(raw: str) -> QrPayload:
    parts = raw.strip().split("|")
    if len(parts) != 4 or parts[0] != PREFIX:
        raise _invalid()
    try:
        session_id, period = int(parts[1]), int(parts[2])
    except ValueError as exc:
        raise _invalid() from exc
    if session_id <= 0 or period < 0 or not parts[3]:
        raise _invalid()
    return QrPayload(session_id, period, parts[3])


def verify(secret: bytes, payload: QrPayload, unix_time: float) -> None:
    """İmza → QR_INVALID; süre → QR_EXPIRED."""
    expected = sign(secret, payload.session_id, payload.period)
    if not hmac.compare_digest(expected, payload.signature):
        raise _invalid()

    current = period_at(unix_time)
    if payload.period == current:
        return
    into_current = unix_time - current * PERIOD_SECONDS
    if payload.period == current - 1 and into_current < TOLERANCE_SECONDS:
        return
    raise AppError(400, "QR_EXPIRED", "QR kodunun süresi doldu, tekrar okut")

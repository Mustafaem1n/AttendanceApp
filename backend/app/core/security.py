import asyncio
import uuid
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from typing import Any, Literal

import jwt
from pwdlib import PasswordHash

from app.core.config import get_settings
from app.core.errors import unauthorized

ALGORITHM = "HS256"
# Girişte verilen token yalnızca talep formunu doldurmaya yeter; talep gönderilince
# öğrencinin "beklemede" durumunu izleyebilmesi için daha uzun ömürlü olanı verilir.
DEVICE_REQUEST_TOKEN_LIFETIME = timedelta(minutes=15)
DEVICE_REQUEST_STATUS_LIFETIME = timedelta(days=7)

TokenType = Literal["access", "refresh", "device_request"]

_password_hash = PasswordHash.recommended()  # Argon2id
# Kullanıcı bulunamadığında da hash doğrulaması yapılır → zamanlama farkı oluşmaz.
_DUMMY_HASH = _password_hash.hash("yoklama-dummy-password")


# Argon2 bilinçli olarak yavaş ve CPU yoğun: olay döngüsünü bloke etmesin diye thread'de
# çalışır (argon2-cffi GIL'i bırakır → eşzamanlı girişler çekirdeklere yayılır).


async def hash_password(password: str) -> str:
    return await asyncio.to_thread(_password_hash.hash, password)


def _verify(password: str, password_hash: str | None) -> tuple[bool, str | None]:
    if password_hash is None:
        _password_hash.verify(password, _DUMMY_HASH)
        return False, None
    return _password_hash.verify_and_update(password, password_hash)


async def verify_password(password: str, password_hash: str | None) -> tuple[bool, str | None]:
    """(doğru mu, gerekiyorsa yeni hash) döner."""
    return await asyncio.to_thread(_verify, password, password_hash)


@dataclass(frozen=True, slots=True)
class TokenPayload:
    sub: int
    type: TokenType
    jti: uuid.UUID
    exp: datetime
    role: str | None = None
    tv: int | None = None
    did: int | None = None
    extra: dict[str, Any] | None = None


def _encode(claims: dict[str, Any], lifetime: timedelta) -> tuple[str, uuid.UUID, datetime]:
    now = datetime.now(UTC)
    jti = uuid.uuid4()
    exp = now + lifetime
    payload = {**claims, "jti": str(jti), "iat": now, "exp": exp}
    return jwt.encode(payload, get_settings().jwt_secret, ALGORITHM), jti, exp


def create_access_token(user_id: int, role: str, token_version: int, device_id: int | None) -> str:
    settings = get_settings()
    token, _, _ = _encode(
        {
            "sub": str(user_id),
            "type": "access",
            "role": role,
            "tv": token_version,
            "did": device_id,
        },
        timedelta(minutes=settings.access_token_minutes),
    )
    return token


def create_refresh_token(
    user_id: int, token_version: int, device_id: int | None
) -> tuple[str, uuid.UUID, datetime]:
    settings = get_settings()
    return _encode(
        {"sub": str(user_id), "type": "refresh", "tv": token_version, "did": device_id},
        timedelta(days=settings.refresh_token_days),
    )


def create_device_request_token(
    user_id: int, device: dict[str, Any], lifetime: timedelta = DEVICE_REQUEST_TOKEN_LIFETIME
) -> str:
    """DEVICE_MISMATCH sonrası yalnızca cihaz değişikliği talebi göndermeye/izlemeye yetkili."""
    token, _, _ = _encode(
        {"sub": str(user_id), "type": "device_request", "device": device},
        lifetime,
    )
    return token


def decode_token(token: str, expected_type: TokenType) -> TokenPayload:
    try:
        data = jwt.decode(
            token,
            get_settings().jwt_secret,
            algorithms=[ALGORITHM],
            options={"require": ["sub", "exp", "jti", "type"]},
        )
    except jwt.ExpiredSignatureError as exc:
        raise unauthorized("TOKEN_EXPIRED") from exc
    except jwt.InvalidTokenError as exc:
        raise unauthorized("TOKEN_INVALID") from exc

    if data.get("type") != expected_type:
        raise unauthorized("TOKEN_INVALID")
    try:
        return TokenPayload(
            sub=int(data["sub"]),
            type=expected_type,
            jti=uuid.UUID(data["jti"]),
            exp=datetime.fromtimestamp(data["exp"], UTC),
            role=data.get("role"),
            tv=data.get("tv"),
            did=data.get("did"),
            extra={"device": data["device"]} if "device" in data else None,
        )
    except (KeyError, TypeError, ValueError) as exc:
        raise unauthorized("TOKEN_INVALID") from exc

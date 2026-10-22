from fastapi import APIRouter, Request, status

from app.core.config import get_settings
from app.core.deps import DbSession, InstallId, Session
from app.core.errors import AppError
from app.core.rate_limit import limiter
from app.models import UserRole
from app.schemas.auth import (
    DeviceOut,
    LoginRequest,
    LoginResponse,
    LogoutRequest,
    MeResponse,
    RefreshRequest,
    RegisterRequest,
    TokenPair,
    UserOut,
)
from app.services import auth as auth_service
from app.services.users import create_user

router = APIRouter(prefix="/auth", tags=["auth"])


def _client_ip(request: Request) -> str:
    # Ters proxy arkasında X-Forwarded-For'dan gelir (uvicorn: FORWARDED_ALLOW_IPS).
    return request.client.host if request.client else "unknown"


@router.post("/register", status_code=status.HTTP_201_CREATED)
async def register(body: RegisterRequest, db: DbSession, request: Request) -> UserOut:
    settings = get_settings()
    limiter.hit(
        f"register:ip:{_client_ip(request)}",
        settings.register_limit_per_ip,
        settings.rate_limit_window_seconds,
    )
    user = await create_user(db, role=UserRole.STUDENT, **body.model_dump())
    return UserOut.model_validate(user, from_attributes=True)


@router.post("/login")
async def login(body: LoginRequest, db: DbSession, request: Request) -> LoginResponse:
    # Yalnızca başarısız girişler sayılır: aynı IP'yi paylaşan (kampüs ağı, ters proxy)
    # yüzlerce öğrencinin normal girişleri birbirini kilitlemez.
    settings = get_settings()
    window = settings.rate_limit_window_seconds
    ip = _client_ip(request)
    keys = {
        f"login:ip:{ip}": settings.login_limit_per_ip,
        f"login:id:{body.identifier.lower()}": settings.login_limit_per_identifier,
    }
    for key, limit in keys.items():
        limiter.check(key, limit, window)
    try:
        user, tokens = await auth_service.login(db, body)
    except AppError as exc:
        if exc.code == "INVALID_CREDENTIALS":
            for key in keys:
                limiter.record(key)
        raise
    return LoginResponse(
        **tokens.model_dump(), user=UserOut.model_validate(user, from_attributes=True)
    )


@router.post("/refresh")
async def refresh(body: RefreshRequest, db: DbSession, install_id: InstallId = None) -> TokenPair:
    return await auth_service.refresh(db, body.refresh_token, install_id)


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
async def logout(body: LogoutRequest, db: DbSession, session: Session) -> None:
    await auth_service.logout(db, session.user, body.refresh_token, body.fcm_token)


@router.get("/me")
async def me(session: Session) -> MeResponse:
    device = (
        DeviceOut.model_validate(session.device, from_attributes=True) if session.device else None
    )
    return MeResponse(
        **UserOut.model_validate(session.user, from_attributes=True).model_dump(), device=device
    )

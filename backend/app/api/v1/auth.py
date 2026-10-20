from fastapi import APIRouter, status

from app.core.deps import DbSession, InstallId, Session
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


@router.post("/register", status_code=status.HTTP_201_CREATED)
async def register(body: RegisterRequest, db: DbSession) -> UserOut:
    user = await create_user(db, role=UserRole.STUDENT, **body.model_dump())
    return UserOut.model_validate(user, from_attributes=True)


@router.post("/login")
async def login(body: LoginRequest, db: DbSession) -> LoginResponse:
    user, tokens = await auth_service.login(db, body)
    return LoginResponse(
        **tokens.model_dump(), user=UserOut.model_validate(user, from_attributes=True)
    )


@router.post("/refresh")
async def refresh(body: RefreshRequest, db: DbSession, install_id: InstallId = None) -> TokenPair:
    return await auth_service.refresh(db, body.refresh_token, install_id)


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
async def logout(body: LogoutRequest, db: DbSession, session: Session) -> None:
    await auth_service.logout(db, session.user, body.refresh_token)


@router.get("/me")
async def me(session: Session) -> MeResponse:
    device = (
        DeviceOut.model_validate(session.device, from_attributes=True) if session.device else None
    )
    return MeResponse(
        **UserOut.model_validate(session.user, from_attributes=True).model_dump(), device=device
    )

from dataclasses import dataclass
from typing import Annotated

from fastapi import Depends, Header
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import forbidden, unauthorized
from app.db.session import get_db
from app.models import Device, User, UserRole
from app.services.auth import authenticate_access

DbSession = Annotated[AsyncSession, Depends(get_db)]
InstallId = Annotated[str | None, Header(alias="X-Install-Id")]

_bearer = HTTPBearer(auto_error=False)


@dataclass(frozen=True, slots=True)
class CurrentSession:
    user: User
    device: Device | None


async def get_current_session(
    db: DbSession,
    install_id: InstallId = None,
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
) -> CurrentSession:
    """Her korumalı istekte: JWT + token_version + (öğrenciyse) X-Install-Id kontrolü."""
    if credentials is None:
        raise unauthorized()
    user, device = await authenticate_access(db, credentials.credentials, install_id)
    return CurrentSession(user, device)


Session = Annotated[CurrentSession, Depends(get_current_session)]


def require_roles(*roles: UserRole) -> object:
    async def checker(session: Session) -> User:
        if session.user.role not in roles:
            raise forbidden()
        return session.user

    return Depends(checker)


CurrentUser = Annotated[User, require_roles(*UserRole)]
SuperAdmin = Annotated[User, require_roles(UserRole.SUPER_ADMIN)]
Teacher = Annotated[User, require_roles(UserRole.ADMIN, UserRole.SUPER_ADMIN)]
Student = Annotated[User, require_roles(UserRole.STUDENT)]

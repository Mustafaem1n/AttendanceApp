from typing import Annotated

from fastapi import APIRouter, Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.core.deps import DbSession, InstallId
from app.core.errors import unauthorized
from app.schemas.devices import CreateDeviceRequest, MyDeviceRequestResponse
from app.services import device_requests

router = APIRouter(prefix="/devices", tags=["devices"])

_bearer = HTTPBearer(auto_error=False)


def _request_token(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
) -> str:
    """DEVICE_MISMATCH yanıtındaki `device_request_token` (normal access token değil)."""
    if credentials is None:
        raise unauthorized()
    return credentials.credentials


RequestToken = Annotated[str, Depends(_request_token)]


@router.post("/change-requests")
async def create_change_request(
    body: CreateDeviceRequest, db: DbSession, token: RequestToken, install_id: InstallId = None
) -> MyDeviceRequestResponse:
    return await device_requests.create_or_update(db, token, install_id, body)


@router.get("/change-requests/mine")
async def my_change_request(
    db: DbSession, token: RequestToken, install_id: InstallId = None
) -> MyDeviceRequestResponse:
    return await device_requests.get_mine(db, token, install_id)

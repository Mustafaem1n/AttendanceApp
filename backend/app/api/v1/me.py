from typing import Annotated

from fastapi import APIRouter, Query

from app.core.deps import DbSession, Session, Student
from app.schemas.auth import EmailChange, PasswordChange, TokenPair, UserOut
from app.schemas.devices import MyDeviceRequest, TransferRequestCreate
from app.schemas.notifications import InboxItem
from app.services import device_requests, notify, profile

router = APIRouter(prefix="/me", tags=["profile"])


@router.put("/password")
async def change_password(body: PasswordChange, db: DbSession, session: Session) -> TokenPair:
    """Diğer oturumlar kapanır; istemci dönen yeni token'ları saklar."""
    return await profile.change_password(
        db, session.user, session.device, body.current_password, body.new_password
    )


@router.put("/email")
async def change_email(body: EmailChange, db: DbSession, session: Session) -> UserOut:
    user = await profile.change_email(db, session.user, body.current_password, body.email)
    return UserOut.model_validate(user, from_attributes=True)


@router.post("/device-transfer", status_code=201)
async def request_device_transfer(
    body: TransferRequestCreate, db: DbSession, student: Student
) -> MyDeviceRequest:
    """Mevcut (bağlı) cihazdan cihaz değiştirme izni ister; sebep öğretmene gider."""
    return await device_requests.create_transfer(db, student, body.message)


@router.get("/device-transfer")
async def my_device_transfer(db: DbSession, student: Student) -> MyDeviceRequest | None:
    return await device_requests.my_transfer(db, student)


@router.get("/notifications")
async def my_notifications(
    db: DbSession, session: Session, limit: Annotated[int, Query(ge=1, le=100)] = 50
) -> list[InboxItem]:
    """Bildirim kutusu: son bildirimler, kullanıcının dilinde."""
    return await notify.inbox(db, session.user.id, session.user.locale, limit)

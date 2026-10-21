from datetime import datetime
from typing import Annotated, Literal

from pydantic import BaseModel, Field, StringConstraints

from app.models import DeviceRequestKind, DeviceRequestStatus, Platform

Message = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=300)]


class CreateDeviceRequest(BaseModel):
    message: Message
    fcm_token: Annotated[str | None, Field(max_length=512)] = None


class DeviceSummary(BaseModel):
    platform: Platform
    model: str | None


class DeviceHistoryItem(DeviceSummary):
    id: int
    is_active: bool
    bound_at: datetime
    revoked_at: datetime | None


class MyDeviceRequest(BaseModel):
    id: int
    kind: DeviceRequestKind
    status: DeviceRequestStatus
    message: str
    new_device: DeviceSummary | None  # izin talebinde yeni cihaz kullanılana kadar yok
    created_at: datetime
    decided_at: datetime | None
    used_at: datetime | None  # izin kullanıldı mı (tek seferlik)


class FcmTokenIn(BaseModel):
    token: Annotated[str, StringConstraints(min_length=10, max_length=4096)]
    platform: Platform
    locale: Literal["tr", "en"] = "tr"  # bildirim metni bu dilde gönderilir


class TransferRequestCreate(BaseModel):
    """Mevcut cihazdan "başka cihaza geçmek istiyorum" talebi; sebep zorunlu."""

    message: Message


class MyDeviceRequestResponse(BaseModel):
    request: MyDeviceRequest | None
    # Talep gönderildikten sonra durumu izlemek için daha uzun ömürlü token.
    device_request_token: str | None = None


class StudentSummary(BaseModel):
    id: int
    first_name: str
    last_name: str
    student_no: str | None
    email: str


class AdminDeviceRequest(BaseModel):
    id: int
    kind: DeviceRequestKind
    status: DeviceRequestStatus
    message: str
    student: StudentSummary
    old_device: DeviceSummary | None
    new_device: DeviceSummary | None
    used_at: datetime | None
    created_at: datetime
    decided_at: datetime | None
    decided_by_name: str | None
    # İzin talebine yalnızca super admin karar verir; öğretmen görür ama karar veremez.
    can_decide: bool

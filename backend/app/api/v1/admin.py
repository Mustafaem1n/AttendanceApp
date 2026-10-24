from fastapi import APIRouter, status

from app.core.deps import DbSession, Teacher
from app.models import DeviceRequestStatus
from app.schemas.auth import TemporaryPassword
from app.schemas.dashboard import TeacherDashboard
from app.schemas.devices import AdminDeviceRequest, DeviceHistoryItem
from app.schemas.students import StudentDetail
from app.services import accounts, dashboard, device_requests, students

router = APIRouter(prefix="/admin", tags=["admin"])


@router.get("/device-requests")
async def list_device_requests(
    db: DbSession, actor: Teacher, status: DeviceRequestStatus | None = None
) -> list[AdminDeviceRequest]:
    return await device_requests.list_for_admin(db, actor, status)


@router.post("/device-requests/{request_id}/approve", status_code=status.HTTP_204_NO_CONTENT)
async def approve_device_request(request_id: int, db: DbSession, actor: Teacher) -> None:
    await device_requests.approve(db, actor, request_id)


@router.post("/device-requests/{request_id}/reject", status_code=status.HTTP_204_NO_CONTENT)
async def reject_device_request(request_id: int, db: DbSession, actor: Teacher) -> None:
    await device_requests.reject(db, actor, request_id)


@router.get("/students/{student_id}")
async def student_detail(student_id: int, db: DbSession, actor: Teacher) -> StudentDetail:
    """Öğrenci detayı: aktif dönemdeki devam durumu (öğretmen: kendi dersleri) + cihazlar."""
    return await students.student_detail(db, actor, student_id)


@router.get("/students/{student_id}/devices")
async def student_devices(
    student_id: int, db: DbSession, actor: Teacher
) -> list[DeviceHistoryItem]:
    devices = await device_requests.device_history(db, actor, student_id)
    return [DeviceHistoryItem.model_validate(d, from_attributes=True) for d in devices]


@router.post("/users/{user_id}/reset-password")
async def reset_password(user_id: int, db: DbSession, actor: Teacher) -> TemporaryPassword:
    """Geçici şifre üretir; kullanıcının tüm oturumları kapanır.
    Öğretmen yalnızca dersine kayıtlı öğrencilerin, super admin herkesin şifresini sıfırlar."""
    return TemporaryPassword(temporary_password=await accounts.reset_password(db, actor, user_id))


@router.get("/dashboard")
async def teacher_dashboard(db: DbSession, teacher: Teacher) -> TeacherDashboard:
    """Web paneli giriş sayfası: açık/son yoklamalar ve devamsızlık riski olan öğrenciler."""
    return await dashboard.teacher_dashboard(db, teacher)

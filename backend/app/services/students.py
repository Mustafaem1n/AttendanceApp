"""Öğrenci detayı (web paneli): bir öğrencinin devam durumu ve cihaz geçmişi tek yerde."""

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models import Course, User, UserRole
from app.schemas.common import StudentBrief
from app.schemas.devices import DeviceHistoryItem
from app.schemas.students import StudentDetail
from app.services import absence, device_requests
from app.services.terms import get_active_term


async def student_detail(db: AsyncSession, actor: User, student_id: int) -> StudentDetail:
    """Öğretmen: aktif dönemde kendi dersine kayıtlı öğrenci ve yalnızca kendi dersleri.
    Super admin: herkes ve tüm dersleri. Yetkisiz öğrenci yokmuş gibi davranılır (404)."""
    student = await db.scalar(
        select(User).where(
            User.id == student_id,
            User.role == UserRole.STUDENT,
            device_requests.visible_students(actor, User.id),
        )
    )
    if student is None:
        raise AppError(404, "NOT_FOUND")

    courses = []
    if await get_active_term(db) is not None:
        rows = await absence.my_attendance(db, student)
        if actor.role is not UserRole.SUPER_ADMIN:
            mine = set(
                await db.scalars(
                    select(Course.id).where(
                        Course.teacher_id == actor.id, Course.id.in_([r.course_id for r in rows])
                    )
                )
            )
            rows = [r for r in rows if r.course_id in mine]
        courses = [await absence.my_course_attendance(db, student, r.course_id) for r in rows]
    devices = await device_requests.device_history(db, actor, student.id)
    return StudentDetail(
        student=StudentBrief.model_validate(student, from_attributes=True),
        is_active=student.is_active,
        courses=courses,
        devices=[DeviceHistoryItem.model_validate(d, from_attributes=True) for d in devices],
    )

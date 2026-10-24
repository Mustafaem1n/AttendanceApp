from datetime import datetime
from typing import Annotated

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import select

from app.core.clock import utcnow
from app.core.deps import DbSession, SuperAdmin
from app.models import User, UserRole
from app.schemas.auth import AdminUserOut, CreateTeacherRequest, SetActiveRequest, UserOut
from app.schemas.courses import AdminCourseOut, CourseTransfer
from app.schemas.dashboard import SystemStats
from app.services import accounts, courses, dashboard
from app.services.users import create_user

router = APIRouter(prefix="/super", tags=["super-admin"])


@router.post("/teachers", status_code=status.HTTP_201_CREATED)
async def create_teacher(body: CreateTeacherRequest, db: DbSession, _: SuperAdmin) -> UserOut:
    user = await create_user(db, role=UserRole.ADMIN, **body.model_dump())
    return UserOut.model_validate(user, from_attributes=True)


@router.get("/teachers")
async def list_teachers(db: DbSession, _: SuperAdmin) -> list[AdminUserOut]:
    teachers = await db.scalars(
        select(User).where(User.role == UserRole.ADMIN).order_by(User.last_name, User.first_name)
    )
    return [AdminUserOut.model_validate(t, from_attributes=True) for t in teachers]


@router.get("/stats")
async def system_stats(
    db: DbSession, _: SuperAdmin, now: Annotated[datetime, Depends(utcnow)]
) -> SystemStats:
    return await dashboard.system_stats(db, now)


@router.get("/users")
async def search_users(
    db: DbSession,
    _: SuperAdmin,
    q: Annotated[str | None, Query(max_length=100)] = None,
    role: UserRole | None = None,
    offset: Annotated[int, Query(ge=0)] = 0,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
) -> list[AdminUserOut]:
    """Kullanıcı arama; sayfalama `offset`/`limit` ile (sonraki sayfa için `limit + 1` iste)."""
    users = await accounts.search(db, q.strip() if q else None, role, offset=offset, limit=limit)
    return [AdminUserOut.model_validate(u, from_attributes=True) for u in users]


@router.delete("/users/{user_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_student(user_id: int, db: DbSession, actor: SuperAdmin) -> None:
    """Öğrenciyi ve tüm verisini kalıcı olarak siler (yalnızca super admin, yalnızca öğrenci)."""
    await accounts.delete_student(db, actor, user_id)


@router.put("/users/{user_id}/active")
async def set_user_active(
    user_id: int, body: SetActiveRequest, db: DbSession, actor: SuperAdmin
) -> AdminUserOut:
    user = await accounts.set_active(db, actor, user_id, body.is_active)
    return AdminUserOut.model_validate(user, from_attributes=True)


@router.get("/courses")
async def all_courses(
    db: DbSession,
    _: SuperAdmin,
    term_id: int | None = None,
    teacher_id: int | None = None,
    q: Annotated[str | None, Query(max_length=100)] = None,
) -> list[AdminCourseOut]:
    """Tüm dersler (varsayılan: aktif dönem), öğretmenleriyle."""
    return await courses.all_courses(db, term_id, teacher_id, q.strip() if q else None)


@router.post("/courses/{course_id}/transfer")
async def transfer_course(
    course_id: int, body: CourseTransfer, db: DbSession, _: SuperAdmin
) -> AdminCourseOut:
    """Dersi başka öğretmene devret (şubeler, öğrenciler ve yoklama geçmişiyle)."""
    return await courses.transfer_course(db, course_id, body.teacher_id)

from fastapi import APIRouter, status
from sqlalchemy import select

from app.core.deps import DbSession, SuperAdmin
from app.models import User, UserRole
from app.schemas.auth import CreateTeacherRequest, UserOut
from app.services.users import create_user

router = APIRouter(prefix="/super", tags=["super-admin"])


@router.post("/teachers", status_code=status.HTTP_201_CREATED)
async def create_teacher(body: CreateTeacherRequest, db: DbSession, _: SuperAdmin) -> UserOut:
    user = await create_user(db, role=UserRole.ADMIN, **body.model_dump())
    return UserOut.model_validate(user, from_attributes=True)


@router.get("/teachers")
async def list_teachers(db: DbSession, _: SuperAdmin) -> list[UserOut]:
    teachers = await db.scalars(
        select(User).where(User.role == UserRole.ADMIN).order_by(User.last_name, User.first_name)
    )
    return [UserOut.model_validate(t, from_attributes=True) for t in teachers]

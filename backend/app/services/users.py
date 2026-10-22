from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.security import hash_password
from app.models import User, UserRole


async def _ensure_unique(db: AsyncSession, email: str, student_no: str | None) -> None:
    if await db.scalar(select(User.id).where(User.email == email)):
        raise AppError(409, "EMAIL_TAKEN")
    if student_no and await db.scalar(select(User.id).where(User.student_no == student_no)):
        raise AppError(409, "STUDENT_NO_TAKEN")


async def create_user(
    db: AsyncSession,
    *,
    role: UserRole,
    first_name: str,
    last_name: str,
    email: str,
    password: str,
    student_no: str | None = None,
) -> User:
    email = email.lower()
    await _ensure_unique(db, email, student_no)
    user = User(
        role=role,
        first_name=first_name,
        last_name=last_name,
        email=email,
        student_no=student_no,
        password_hash=await hash_password(password),
    )
    db.add(user)
    try:
        await db.commit()
    except IntegrityError as exc:  # eşzamanlı kayıt yarışı
        await db.rollback()
        code = "STUDENT_NO_TAKEN" if "student_no" in str(exc.orig) else "EMAIL_TAKEN"
        raise AppError(409, code) from exc
    await db.refresh(user)
    return user

from fastapi import APIRouter, status

from app.core.deps import DbSession, Teacher
from app.schemas.courses import (
    CourseCreate,
    CourseOut,
    CourseUpdate,
    DeleteResult,
    ScheduleEntry,
    SectionIn,
    SectionOut,
    SectionStudent,
)
from app.services import courses as course_service

router = APIRouter(prefix="/admin", tags=["courses"])


@router.get("/courses")
async def list_courses(
    db: DbSession, teacher: Teacher, term_id: int | None = None, include_archived: bool = False
) -> list[CourseOut]:
    return await course_service.list_courses(db, teacher, term_id, include_archived)


@router.post("/courses", status_code=status.HTTP_201_CREATED)
async def create_course(body: CourseCreate, db: DbSession, teacher: Teacher) -> CourseOut:
    """Aynı kodla dersin varsa şube o derse eklenir."""
    return await course_service.create_course(db, teacher, body)


@router.get("/courses/{course_id}")
async def get_course(course_id: int, db: DbSession, teacher: Teacher) -> CourseOut:
    return await course_service.get_course(db, teacher, course_id)


@router.put("/courses/{course_id}")
async def update_course(
    course_id: int, body: CourseUpdate, db: DbSession, teacher: Teacher
) -> CourseOut:
    return await course_service.update_course(db, teacher, course_id, body)


@router.delete("/courses/{course_id}")
async def delete_course(course_id: int, db: DbSession, teacher: Teacher) -> DeleteResult:
    return DeleteResult(result=await course_service.delete_course(db, teacher, course_id))


@router.post("/courses/{course_id}/sections", status_code=status.HTTP_201_CREATED)
async def add_section(
    course_id: int, body: SectionIn, db: DbSession, teacher: Teacher
) -> CourseOut:
    return await course_service.add_section(db, teacher, course_id, body)


@router.put("/sections/{section_id}")
async def update_section(
    section_id: int, body: SectionIn, db: DbSession, teacher: Teacher
) -> SectionOut:
    return await course_service.update_section(db, teacher, section_id, body)


@router.delete("/sections/{section_id}")
async def delete_section(section_id: int, db: DbSession, teacher: Teacher) -> DeleteResult:
    return DeleteResult(result=await course_service.delete_section(db, teacher, section_id))


@router.get("/sections/{section_id}/students")
async def section_students(
    section_id: int, db: DbSession, teacher: Teacher
) -> list[SectionStudent]:
    return await course_service.section_students(db, teacher, section_id)


@router.get("/schedule")
async def schedule(db: DbSession, teacher: Teacher) -> list[ScheduleEntry]:
    return await course_service.teacher_schedule(db, teacher)

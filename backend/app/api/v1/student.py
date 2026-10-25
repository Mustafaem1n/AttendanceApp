from typing import Annotated

from fastapi import APIRouter, Query, status

from app.core.deps import DbSession, Student
from app.schemas.absence import (
    AttendanceHistoryItem,
    MyCourseAttendance,
    MyCourseAttendanceDetail,
)
from app.schemas.courses import (
    CourseCode,
    EnrollmentCreate,
    EnrollmentOut,
    ScheduleEntry,
    SearchResult,
)
from app.services import absence, enrollments

router = APIRouter(tags=["student"])


@router.get("/courses/search")
async def search_courses(
    code: Annotated[CourseCode, Query()], db: DbSession, student: Student
) -> list[SearchResult]:
    return await enrollments.search(db, student, code)


@router.post("/enrollments", status_code=status.HTTP_201_CREATED)
async def enroll(body: EnrollmentCreate, db: DbSession, student: Student) -> EnrollmentOut:
    return await enrollments.enroll(db, student, body.section_id)


@router.delete("/enrollments/{enrollment_id}", status_code=status.HTTP_204_NO_CONTENT)
async def leave(enrollment_id: int, db: DbSession, student: Student) -> None:
    await enrollments.leave(db, student, enrollment_id)


@router.get("/me/enrollments")
async def my_enrollments(db: DbSession, student: Student) -> list[EnrollmentOut]:
    return await enrollments.my_enrollments(db, student)


@router.get("/me/schedule")
async def my_schedule(db: DbSession, student: Student) -> list[ScheduleEntry]:
    return await enrollments.my_schedule(db, student)


@router.get("/me/attendance")
async def my_attendance(db: DbSession, student: Student) -> list[MyCourseAttendance]:
    """Tüm derslerimde devam özeti (bar verileri)."""
    return await absence.my_attendance(db, student)


@router.get("/me/attendance-history")
async def my_attendance_history(db: DbSession, student: Student) -> list[AttendanceHistoryItem]:
    """Aktif dönemdeki tüm oturum kayıtlarım (takvim görünümü)."""
    return await absence.my_history(db, student)


@router.get("/me/attendance/{course_id}")
async def my_course_attendance(
    course_id: int, db: DbSession, student: Student
) -> MyCourseAttendanceDetail:
    return await absence.my_course_attendance(db, student, course_id)

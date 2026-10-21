"""Öğrencinin derse katılması / ayrılması ve programı (FR-30 … FR-33, FR-41)."""

from collections import defaultdict
from datetime import UTC, datetime

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.errors import AppError
from app.models import Course, Enrollment, Section, User
from app.schemas.courses import (
    EnrollmentOut,
    ScheduleEntry,
    SearchResult,
    SearchSection,
    SlotOut,
)
from app.services.courses import schedule_entry, schedule_query
from app.services.terms import require_active_term


def _search_section(section: Section, enrolled_section_id: int | None) -> SearchSection:
    return SearchSection(
        id=section.id,
        name=section.name,
        classroom=section.classroom,
        slots=[SlotOut.model_validate(s, from_attributes=True) for s in section.slots],
        is_enrolled=section.id == enrolled_section_id,
    )


async def _active_enrollments(db: AsyncSession, student: User) -> dict[int, Enrollment]:
    """course_id → aktif kayıt."""
    rows = await db.scalars(
        select(Enrollment).where(Enrollment.student_id == student.id, Enrollment.left_at.is_(None))
    )
    return {e.course_id: e for e in rows}


async def search(db: AsyncSession, student: User, code: str) -> list[SearchResult]:
    """Aktif dönemde koduyla başlayan dersler (FR-31)."""
    term = await require_active_term(db)
    sections = await db.scalars(
        select(Section)
        .join(Course)
        .where(
            Course.term_id == term.id,
            Course.code.startswith(code, autoescape=True),
            ~Course.is_archived,
            ~Section.is_archived,
        )
        .options(
            selectinload(Section.slots),
            selectinload(Section.course).selectinload(Course.teacher),
        )
        .order_by(Course.code, Course.id, Section.name)
        .limit(100)
    )
    enrolled = await _active_enrollments(db, student)

    grouped: dict[int, list[Section]] = defaultdict(list)
    for section in sections:
        grouped[section.course_id].append(section)

    results = []
    for course_sections in grouped.values():
        course = course_sections[0].course
        enrollment = enrolled.get(course.id)
        enrolled_section_id = enrollment.section_id if enrollment else None
        results.append(
            SearchResult(
                course_id=course.id,
                code=course.code,
                name=course.name,
                teacher_name=f"{course.teacher.first_name} {course.teacher.last_name}",
                enrolled_section_id=enrolled_section_id,
                sections=[_search_section(s, enrolled_section_id) for s in course_sections],
            )
        )
    return results


async def _enrollment_out(db: AsyncSession, enrollment_id: int) -> EnrollmentOut:
    e = await db.scalar(
        select(Enrollment)
        .where(Enrollment.id == enrollment_id)
        .options(
            selectinload(Enrollment.section).selectinload(Section.slots),
            selectinload(Enrollment.section)
            .selectinload(Section.course)
            .selectinload(Course.teacher),
        )
    )
    if e is None:
        raise AppError(404, "NOT_FOUND")
    course = e.section.course
    return EnrollmentOut(
        id=e.id,
        course_id=course.id,
        course_code=course.code,
        course_name=course.name,
        teacher_name=f"{course.teacher.first_name} {course.teacher.last_name}",
        absence_limit_pct=course.absence_limit_pct,
        section=_search_section(e.section, e.section_id),
        enrolled_at=e.enrolled_at,
    )


def _already_enrolled(section_id: int | None) -> AppError:
    return AppError(
        409,
        "ALREADY_ENROLLED",
        "Bu derste zaten bir şubeye kayıtlısın",
        {"section_id": section_id},
    )


async def enroll(db: AsyncSession, student: User, section_id: int) -> EnrollmentOut:
    term = await require_active_term(db)
    section = await db.scalar(
        select(Section)
        .join(Course)
        .where(
            Section.id == section_id,
            Course.term_id == term.id,
            ~Course.is_archived,
            ~Section.is_archived,
        )
    )
    if section is None:
        raise AppError(404, "NOT_FOUND")

    existing = (await _active_enrollments(db, student)).get(section.course_id)
    if existing is not None:
        raise _already_enrolled(existing.section_id)

    enrollment = Enrollment(
        student_id=student.id, section_id=section.id, course_id=section.course_id
    )
    db.add(enrollment)
    try:
        await db.commit()
    except IntegrityError as exc:  # aynı anda iki şubeye katılma denemesi
        await db.rollback()
        raise _already_enrolled(None) from exc
    return await _enrollment_out(db, enrollment.id)


async def leave(db: AsyncSession, student: User, enrollment_id: int) -> None:
    """Dersten ayrılma; yoklama geçmişi korunur (FR-33)."""
    term = await require_active_term(db)
    row = (
        await db.execute(
            select(Enrollment, Course.term_id)
            .join(Course, Course.id == Enrollment.course_id)
            .where(
                Enrollment.id == enrollment_id,
                Enrollment.student_id == student.id,
                Enrollment.left_at.is_(None),
            )
        )
    ).one_or_none()
    if row is None:
        raise AppError(404, "NOT_FOUND")
    enrollment, term_id = row
    if term_id != term.id:
        raise AppError(409, "TERM_CLOSED", "Geçmiş dönemin derslerinden ayrılamazsın")
    enrollment.left_at = datetime.now(UTC)
    await db.commit()


async def my_enrollments(db: AsyncSession, student: User) -> list[EnrollmentOut]:
    term = await require_active_term(db)
    ids = await db.scalars(
        select(Enrollment.id)
        .join(Course, Course.id == Enrollment.course_id)
        .where(
            Enrollment.student_id == student.id,
            Enrollment.left_at.is_(None),
            Course.term_id == term.id,
        )
        .order_by(Course.code)
    )
    return [await _enrollment_out(db, i) for i in ids]


async def my_schedule(db: AsyncSession, student: User) -> list[ScheduleEntry]:
    term = await require_active_term(db)
    query = (
        schedule_query()
        .join(Enrollment, Enrollment.section_id == Section.id)
        .where(
            Enrollment.student_id == student.id,
            Enrollment.left_at.is_(None),
            Course.term_id == term.id,
        )
    )
    return [schedule_entry(*row) for row in (await db.execute(query))]

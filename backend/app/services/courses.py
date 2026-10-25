"""Ders, şube ve program yönetimi (FR-20 … FR-24, FR-40, FR-43)."""

from collections.abc import Iterable, Sequence
from datetime import UTC, datetime

from sqlalchemy import Select, exists, func, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.errors import AppError
from app.core.sql import LIKE_ESCAPE, contains_pattern
from app.models import (
    AttendanceSession,
    Course,
    Enrollment,
    ScheduleSlot,
    Section,
    User,
    UserRole,
)
from app.schemas.common import StudentBrief, UserBrief
from app.schemas.courses import (
    AdminCourseOut,
    CourseCreate,
    CourseOut,
    CourseUpdate,
    ScheduleEntry,
    SectionIn,
    SectionOut,
    SectionStudent,
    SlotIn,
    SlotOut,
)
from app.services.absence import section_summaries
from app.services.terms import require_active_term

WEEKDAYS_TR = ["Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi", "Pazar"]


def _not_found() -> AppError:
    return AppError(404, "NOT_FOUND")


async def _lock_teacher(db: AsyncSession, teacher_id: int) -> None:
    """Aynı öğretmenin eşzamanlı ders değişiklikleri sıraya girer (çakışma kontrolü için)."""
    await db.execute(select(User.id).where(User.id == teacher_id).with_for_update())


# --- Çakışma kontrolü (FR-23) --------------------------------------------------------


def _overlaps(a: SlotIn, b: SlotIn | ScheduleSlot) -> bool:
    return a.weekday == b.weekday and a.start_time < b.end_time and b.start_time < a.end_time


def _fmt(slot: SlotIn | ScheduleSlot) -> dict[str, object]:
    return {
        "weekday": slot.weekday,
        "start_time": slot.start_time.isoformat("minutes"),
        "end_time": slot.end_time.isoformat("minutes"),
    }


async def _check_conflicts(
    db: AsyncSession,
    teacher_id: int,
    term_id: int,
    slots: Sequence[SlotIn],
    exclude_section_id: int | None = None,
) -> None:
    conflicts: list[dict[str, object]] = []

    # Formdaki satırlar kendi aralarında çakışmamalı
    for i, a in enumerate(slots):
        for b in slots[i + 1 :]:
            if _overlaps(a, b):
                conflicts.append({**_fmt(a), "course_code": None, "section_name": None})

    query = (
        select(ScheduleSlot, Course.code, Section.name)
        .join(Section, Section.id == ScheduleSlot.section_id)
        .join(Course, Course.id == Section.course_id)
        .where(
            Course.teacher_id == teacher_id,
            Course.term_id == term_id,
            ~Course.is_archived,
            ~Section.is_archived,
            ScheduleSlot.weekday.in_({s.weekday for s in slots}),
        )
    )
    if exclude_section_id is not None:
        query = query.where(Section.id != exclude_section_id)
    for existing, code, section_name in (await db.execute(query)).all():
        if any(_overlaps(new, existing) for new in slots):
            conflicts.append({**_fmt(existing), "course_code": code, "section_name": section_name})

    if conflicts:
        raise AppError(
            409,
            "SCHEDULE_CONFLICT",
            "Aynı gün ve saatte başka bir dersin var",
            {"conflicts": conflicts},
        )


# --- Okuma ---------------------------------------------------------------------------


async def _student_counts(db: AsyncSession, section_ids: Iterable[int]) -> dict[int, int]:
    ids = list(section_ids)
    if not ids:
        return {}
    rows = await db.execute(
        select(Enrollment.section_id, func.count())
        .where(Enrollment.section_id.in_(ids), Enrollment.left_at.is_(None))
        .group_by(Enrollment.section_id)
    )
    return {section_id: count for section_id, count in rows}


def section_out(section: Section, student_count: int = 0) -> SectionOut:
    return SectionOut(
        id=section.id,
        name=section.name,
        classroom=section.classroom,
        is_archived=section.is_archived,
        slots=[SlotOut.model_validate(s, from_attributes=True) for s in section.slots],
        student_count=student_count,
    )


async def _course_out(db: AsyncSession, course: Course, include_archived: bool) -> CourseOut:
    sections = [s for s in course.sections if include_archived or not s.is_archived]
    counts = await _student_counts(db, (s.id for s in sections))
    return CourseOut(
        id=course.id,
        term_id=course.term_id,
        code=course.code,
        name=course.name,
        absence_limit=course.absence_limit,
        qr_auto_enroll=course.qr_auto_enroll,
        is_archived=course.is_archived,
        sections=[section_out(s, counts.get(s.id, 0)) for s in sections],
    )


_WITH_SECTIONS = selectinload(Course.sections).selectinload(Section.slots)


async def _own_course(db: AsyncSession, teacher: User, course_id: int) -> Course:
    course = await db.scalar(
        select(Course)
        .where(Course.id == course_id, Course.teacher_id == teacher.id)
        .options(_WITH_SECTIONS)
        .execution_options(populate_existing=True)
    )
    if course is None:
        raise _not_found()  # başka öğretmenin dersi de "yok" sayılır (NFR-07)
    return course


async def _own_section(db: AsyncSession, teacher: User, section_id: int) -> Section:
    section = await db.scalar(
        select(Section)
        .join(Course)
        .where(Section.id == section_id, Course.teacher_id == teacher.id)
        .options(selectinload(Section.slots), selectinload(Section.course))
    )
    if section is None:
        raise _not_found()
    return section


async def list_courses(
    db: AsyncSession, teacher: User, term_id: int | None, include_archived: bool
) -> list[CourseOut]:
    if term_id is None:
        term_id = (await require_active_term(db)).id
    query = (
        select(Course)
        .where(Course.teacher_id == teacher.id, Course.term_id == term_id)
        .options(_WITH_SECTIONS)
        .order_by(Course.code)
    )
    if not include_archived:
        query = query.where(~Course.is_archived)
    courses = await db.scalars(query)
    return [await _course_out(db, c, include_archived) for c in courses]


async def get_course(db: AsyncSession, teacher: User, course_id: int) -> CourseOut:
    return await _course_out(db, await _own_course(db, teacher, course_id), include_archived=True)


# --- Yazma ---------------------------------------------------------------------------


def _new_section(body: SectionIn) -> Section:
    return Section(
        name=body.name,
        classroom=body.classroom,
        slots=[ScheduleSlot(**slot.model_dump()) for slot in body.slots],
    )


async def _commit(db: AsyncSession) -> None:
    try:
        await db.commit()
    except IntegrityError as exc:
        await db.rollback()
        message = str(exc.orig)
        if "uq_sections_active_name" in message:
            raise AppError(409, "SECTION_NAME_TAKEN", "Bu derste aynı adlı bir şube var") from exc
        if "uq_courses_term_id" in message:
            raise AppError(409, "COURSE_CODE_TAKEN", "Bu kodla bir dersin zaten var") from exc
        raise


async def create_course(db: AsyncSession, teacher: User, body: CourseCreate) -> CourseOut:
    """Aynı kodla dersin varsa yeni şube o derse eklenir (FR-22)."""
    term = await require_active_term(db)
    await _lock_teacher(db, teacher.id)
    await _check_conflicts(db, teacher.id, term.id, body.section.slots)

    course = await db.scalar(
        select(Course)
        .where(Course.term_id == term.id, Course.teacher_id == teacher.id, Course.code == body.code)
        .options(_WITH_SECTIONS)
    )
    if course is None:
        course = Course(
            term_id=term.id,
            teacher_id=teacher.id,
            code=body.code,
            name=body.name,
            absence_limit=body.absence_limit,
            qr_auto_enroll=body.qr_auto_enroll,
            sections=[],
        )
        db.add(course)
    elif course.is_archived:
        # Arşivlenmiş dersi aynı kodla yeniden açmak: bilgileri güncelle
        course.is_archived = False
        course.name = body.name
        course.absence_limit = body.absence_limit
        course.qr_auto_enroll = body.qr_auto_enroll

    course.sections.append(_new_section(body.section))
    await _commit(db)
    return await get_course(db, teacher, course.id)


async def add_section(
    db: AsyncSession, teacher: User, course_id: int, body: SectionIn
) -> CourseOut:
    course = await _own_course(db, teacher, course_id)
    await _lock_teacher(db, teacher.id)
    await _check_conflicts(db, teacher.id, course.term_id, body.slots)
    course.is_archived = False
    course.sections.append(_new_section(body))
    await _commit(db)
    return await get_course(db, teacher, course.id)


async def update_course(
    db: AsyncSession, teacher: User, course_id: int, body: CourseUpdate
) -> CourseOut:
    course = await _own_course(db, teacher, course_id)
    course.code = body.code
    course.name = body.name
    course.absence_limit = body.absence_limit
    course.qr_auto_enroll = body.qr_auto_enroll
    await _commit(db)
    return await get_course(db, teacher, course.id)


async def update_section(
    db: AsyncSession, teacher: User, section_id: int, body: SectionIn
) -> SectionOut:
    section = await _own_section(db, teacher, section_id)
    if section.is_archived:
        raise AppError(409, "SECTION_ARCHIVED", "Arşivlenmiş şube düzenlenemez")
    await _lock_teacher(db, teacher.id)
    await _check_conflicts(
        db, teacher.id, section.course.term_id, body.slots, exclude_section_id=section.id
    )
    section.name = body.name
    section.classroom = body.classroom
    section.slots = [ScheduleSlot(**slot.model_dump()) for slot in body.slots]
    await _commit(db)
    counts = await _student_counts(db, [section.id])
    await db.refresh(section, ["slots"])
    return section_out(section, counts.get(section.id, 0))


async def _has_history(db: AsyncSession, section_id: int) -> bool:
    """Kayıt veya yoklama geçmişi olan şube silinmez, arşivlenir (FR-24)."""
    enrollment = select(Enrollment.id).where(Enrollment.section_id == section_id)
    session = select(AttendanceSession.id).where(AttendanceSession.section_id == section_id)
    return bool(await db.scalar(select(exists(enrollment) | exists(session))))


async def _delete_or_archive(db: AsyncSession, section: Section) -> str:
    if await _has_history(db, section.id):
        section.is_archived = True
        # Arşivlenen şubedeki öğrenciler dersten ayrılmış sayılır; kayıtları (geçmiş) korunur.
        await db.execute(
            update(Enrollment)
            .where(Enrollment.section_id == section.id, Enrollment.left_at.is_(None))
            .values(left_at=datetime.now(UTC))
        )
        return "archived"
    await db.delete(section)
    return "deleted"


async def delete_section(db: AsyncSession, teacher: User, section_id: int) -> str:
    section = await _own_section(db, teacher, section_id)
    if section.is_archived:
        return "archived"
    result = await _delete_or_archive(db, section)
    await db.commit()
    return result


async def delete_course(db: AsyncSession, teacher: User, course_id: int) -> str:
    course = await _own_course(db, teacher, course_id)
    results = [
        "archived" if s.is_archived else await _delete_or_archive(db, s)
        for s in list(course.sections)
    ]
    if "archived" in results:
        course.is_archived = True
        await db.commit()
        return "archived"
    await db.delete(course)
    await db.commit()
    return "deleted"


# --- Program ve öğrenci listesi -----------------------------------------------------


def schedule_query() -> Select[ScheduleSlot, Section, Course, User]:
    return (
        select(ScheduleSlot, Section, Course, User)
        .join(Section, Section.id == ScheduleSlot.section_id)
        .join(Course, Course.id == Section.course_id)
        .join(User, User.id == Course.teacher_id)
        .where(~Section.is_archived, ~Course.is_archived)
        .order_by(ScheduleSlot.weekday, ScheduleSlot.start_time)
    )


def schedule_entry(
    slot: ScheduleSlot, section: Section, course: Course, teacher: User
) -> ScheduleEntry:
    return ScheduleEntry(
        slot_id=slot.id,
        weekday=slot.weekday,
        start_time=slot.start_time,
        end_time=slot.end_time,
        course_id=course.id,
        course_code=course.code,
        course_name=course.name,
        section_id=section.id,
        section_name=section.name,
        classroom=section.classroom,
        teacher_name=f"{teacher.first_name} {teacher.last_name}",
    )


async def teacher_schedule(db: AsyncSession, teacher: User) -> list[ScheduleEntry]:
    term = await require_active_term(db)
    query = schedule_query().where(Course.teacher_id == teacher.id, Course.term_id == term.id)
    return [schedule_entry(*row) for row in (await db.execute(query))]


async def section_students(
    db: AsyncSession, teacher: User, section_id: int
) -> list[SectionStudent]:
    """Şube öğrencileri + devamsızlık özeti (FR-43)."""
    section = await _own_section(db, teacher, section_id)
    rows = (
        await db.execute(
            select(Enrollment, User)
            .join(User, User.id == Enrollment.student_id)
            .where(Enrollment.section_id == section_id, Enrollment.left_at.is_(None))
            .order_by(User.last_name, User.first_name)
        )
    ).all()
    summaries = await section_summaries(db, section, (u.id for _, u in rows))
    return [
        SectionStudent(
            enrollment_id=e.id,
            student=StudentBrief.model_validate(u, from_attributes=True),
            enrolled_at=e.enrolled_at,
            attendance=summaries[u.id],
        )
        for e, u in rows
    ]


# --- Super admin: tüm dersler ve devir -------------------------------------------------


async def _admin_course_out(db: AsyncSession, course: Course, teacher: User) -> AdminCourseOut:
    out = await _course_out(db, course, include_archived=False)
    return AdminCourseOut(
        **out.model_dump(), teacher=UserBrief.model_validate(teacher, from_attributes=True)
    )


async def all_courses(
    db: AsyncSession, term_id: int | None, teacher_id: int | None, query: str | None
) -> list[AdminCourseOut]:
    """Bir dönemdeki (varsayılan: aktif) tüm dersler; öğretmene veya koda/ada göre süzülür."""
    if term_id is None:
        term_id = (await require_active_term(db)).id
    stmt = (
        select(Course, User)
        .join(User, User.id == Course.teacher_id)
        .where(Course.term_id == term_id, ~Course.is_archived)
        .options(_WITH_SECTIONS)
        .order_by(Course.code, User.last_name)
    )
    if teacher_id is not None:
        stmt = stmt.where(Course.teacher_id == teacher_id)
    if query:
        pattern = contains_pattern(query)
        stmt = stmt.where(
            Course.code.ilike(pattern, escape=LIKE_ESCAPE)
            | Course.name.ilike(pattern, escape=LIKE_ESCAPE)
        )
    return [await _admin_course_out(db, c, t) for c, t in (await db.execute(stmt)).all()]


async def transfer_course(db: AsyncSession, course_id: int, teacher_id: int) -> AdminCourseOut:
    """Dersi (tüm şubeleri, öğrencileri ve yoklama geçmişiyle) başka öğretmene devreder.
    Örn. dönem ortasında öğretmen değişti / ayrıldı. Yeni öğretmenin programıyla çakışamaz."""
    course = await db.scalar(
        select(Course).where(Course.id == course_id).options(_WITH_SECTIONS).with_for_update()
    )
    if course is None:
        raise _not_found()
    target = await db.scalar(
        select(User).where(
            User.id == teacher_id,
            User.role.in_((UserRole.ADMIN, UserRole.SUPER_ADMIN)),
            User.is_active,
        )
    )
    if target is None:
        raise AppError(404, "TEACHER_NOT_FOUND", "Öğretmen bulunamadı veya hesabı kapalı")
    if course.teacher_id != target.id:
        await _lock_teacher(db, target.id)
        if await db.scalar(
            select(Course.id).where(
                Course.term_id == course.term_id,
                Course.teacher_id == target.id,
                Course.code == course.code,
            )
        ):
            raise AppError(409, "COURSE_CODE_TAKEN", "Öğretmenin bu kodla bir dersi zaten var")
        slots = [
            SlotIn(weekday=s.weekday, start_time=s.start_time, end_time=s.end_time)
            for section in course.sections
            if not section.is_archived
            for s in section.slots
        ]
        if slots:
            await _check_conflicts(db, target.id, course.term_id, slots)
        course.teacher_id = target.id
        await _commit(db)
    return await _admin_course_out(db, course, target)

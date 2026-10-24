"""Web paneli gösterge sayfaları: öğretmen özeti ve sistem istatistikleri."""

from datetime import datetime, time, timedelta

from sqlalchemy import Select, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import (
    AttendanceSession,
    Course,
    DeviceChangeRequest,
    DeviceRequestStatus,
    Enrollment,
    Section,
    SessionStatus,
    User,
    UserRole,
)
from app.schemas.common import StudentBrief
from app.schemas.courses import TermOut
from app.schemas.dashboard import AtRiskStudent, SystemStats, TeacherDashboard
from app.services import attendance
from app.services.absence import course_counts, summarize
from app.services.schedule_match import local_now
from app.services.terms import get_active_term

RECENT_SESSIONS = 10


async def _at_risk(db: AsyncSession, teacher: User, term_id: int) -> list[AtRiskStudent]:
    courses = list(
        await db.scalars(
            select(Course).where(
                Course.teacher_id == teacher.id,
                Course.term_id == term_id,
                ~Course.is_archived,
                Course.absence_limit.is_not(None),
            )
        )
    )
    result: list[AtRiskStudent] = []
    for course in courses:
        rows = list(
            await db.execute(
                select(Enrollment, Section, User)
                .join(Section, Section.id == Enrollment.section_id)
                .join(User, User.id == Enrollment.student_id)
                .where(Enrollment.course_id == course.id, Enrollment.left_at.is_(None))
            )
        )
        counts = await course_counts(db, course.id, [u.id for _, _, u in rows])
        for _, section, student in rows:
            summary = summarize(course.absence_limit, *counts.get(student.id, (0, 0)))
            # Hak tanımlıysa ve en az bir devamsızlıkla 1 hak kaldı / bitti / aşıldı
            if summary.remaining is not None and summary.remaining <= 1 and summary.absent > 0:
                result.append(
                    AtRiskStudent(
                        student=StudentBrief.model_validate(student, from_attributes=True),
                        course_id=course.id,
                        course_code=course.code,
                        section_id=section.id,
                        section_name=section.name,
                        summary=summary,
                    )
                )
    result.sort(key=lambda r: (r.summary.remaining or 0, r.course_code, r.student.last_name))
    return result


async def teacher_dashboard(db: AsyncSession, teacher: User) -> TeacherDashboard:
    term = await get_active_term(db)
    open_sessions = [
        await attendance.summary(db, s) for s in await attendance.open_sessions_of(db, teacher)
    ]
    if term is None:
        return TeacherDashboard(open_sessions=open_sessions, recent_sessions=[], at_risk=[])
    recent = await db.scalars(
        select(AttendanceSession)
        .join(Section, Section.id == AttendanceSession.section_id)
        .join(Course, Course.id == Section.course_id)
        .where(
            Course.teacher_id == teacher.id,
            Course.term_id == term.id,
            AttendanceSession.status == SessionStatus.CLOSED,
        )
        .options(attendance.LOAD_COURSE)
        .order_by(AttendanceSession.started_at.desc(), AttendanceSession.id.desc())
        .limit(RECENT_SESSIONS)
    )
    return TeacherDashboard(
        open_sessions=open_sessions,
        recent_sessions=[await attendance.summary(db, s) for s in recent],
        at_risk=await _at_risk(db, teacher, term.id),
    )


async def _count(db: AsyncSession, query: Select[int]) -> int:
    return int(await db.scalar(query) or 0)


async def system_stats(db: AsyncSession, now: datetime) -> SystemStats:
    term = await get_active_term(db)
    day = local_now(now).date()
    tz = local_now(now).tzinfo
    start = datetime.combine(day, time.min, tz)
    count = func.count()
    return SystemStats(
        active_term=TermOut.model_validate(term, from_attributes=True) if term else None,
        teachers=await _count(db, select(count).where(User.role == UserRole.ADMIN, User.is_active)),
        students=await _count(
            db, select(count).where(User.role == UserRole.STUDENT, User.is_active)
        ),
        disabled_accounts=await _count(db, select(count).where(~User.is_active)),
        courses=0
        if term is None
        else await _count(db, select(count).where(Course.term_id == term.id, ~Course.is_archived)),
        sessions_today=await _count(
            db,
            select(count).where(
                AttendanceSession.started_at >= start,
                AttendanceSession.started_at < start + timedelta(days=1),
            ),
        ),
        open_sessions=await _count(
            db,
            select(count).where(
                AttendanceSession.status == SessionStatus.OPEN, AttendanceSession.ends_at > now
            ),
        ),
        pending_requests=await _count(
            db,
            select(count).where(DeviceChangeRequest.status == DeviceRequestStatus.PENDING),
        ),
    )

"""Devamsızlık hesaplama (FR-80 … FR-83) ve elle düzeltme (FR-72)."""

from collections import defaultdict
from collections.abc import Iterable, Sequence
from datetime import UTC, datetime

from sqlalchemy import Row, func, select
from sqlalchemy.dialects.postgresql import distinct_on
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models import (
    AttendanceAudit,
    AttendanceRecord,
    AttendanceSession,
    AttendanceStatus,
    Course,
    Enrollment,
    RecordSource,
    Section,
    SessionStatus,
    User,
)
from app.schemas.absence import (
    AbsenceLevel,
    AbsenceSummary,
    AttendanceHistoryItem,
    MyCourseAttendance,
    MyCourseAttendanceDetail,
    MySessionRecord,
    SessionRosterEntry,
)
from app.schemas.common import StudentBrief
from app.services import notify
from app.services.terms import require_active_term

# --- Saf hesaplar --------------------------------------------------------------------


def level_for(absent: int, limit: int) -> AbsenceLevel:
    """Yeşil < %50 ≤ sarı < %100 ≤ kırmızı (hak bitti / aşıldı)."""
    if limit == 0:
        return AbsenceLevel.RED if absent > 0 else AbsenceLevel.GREEN
    ratio = absent / limit
    if ratio >= 1:
        return AbsenceLevel.RED
    return AbsenceLevel.YELLOW if ratio >= 0.5 else AbsenceLevel.GREEN


def summarize(limit: int | None, present: int, absent: int) -> AbsenceSummary:
    return AbsenceSummary(
        held_sessions=present + absent,
        present=present,
        absent=absent,
        absence_limit=limit,
        remaining=None if limit is None else limit - absent,
        level=None if limit is None else level_for(absent, limit),
    )


# --- Veritabanı yardımcıları ---------------------------------------------------------


async def course_counts(
    db: AsyncSession, course_id: int, student_ids: Iterable[int]
) -> dict[int, tuple[int, int]]:
    """öğrenci → (geldi, gelmedi). Öğrenci şube değiştirdiyse eski şubedeki kayıtlar da sayılır.

    Gelmedi kaydı oturum kapanınca yazılır; açık oturumda yalnızca okutanlar sayılır.
    """
    ids = list(student_ids)
    counts: dict[int, list[int]] = defaultdict(lambda: [0, 0])
    if not ids:
        return {}
    rows = await db.execute(
        select(AttendanceRecord.student_id, AttendanceRecord.status, func.count())
        .join(AttendanceSession, AttendanceSession.id == AttendanceRecord.session_id)
        .join(Section, Section.id == AttendanceSession.section_id)
        .where(Section.course_id == course_id, AttendanceRecord.student_id.in_(ids))
        .group_by(AttendanceRecord.student_id, AttendanceRecord.status)
    )
    for student_id, status, n in rows:
        counts[student_id][0 if status is AttendanceStatus.PRESENT else 1] += n
    return {sid: (c[0], c[1]) for sid, c in counts.items()}


async def section_summaries(
    db: AsyncSession, section: Section, student_ids: Iterable[int]
) -> dict[int, AbsenceSummary]:
    ids = list(student_ids)
    counts = await course_counts(db, section.course_id, ids)
    limit = section.course.absence_limit
    return {sid: summarize(limit, *counts.get(sid, (0, 0))) for sid in ids}


async def absence_alerts(
    db: AsyncSession, course_id: int, student_ids: Iterable[int]
) -> list[notify.Note]:
    """Yeni devamsızlıktan sonra eşik geçildiyse bildirim (FR-82): 1 hak kaldı / sınır aşıldı.

    Yalnızca eşiğe tam denk gelindiğinde gönderilir, böylece her eşik bir kez bildirilir.
    """
    ids = list(student_ids)
    course = await db.get(Course, course_id)
    if course is None or course.absence_limit is None or not ids:
        return []
    counts = await course_counts(db, course_id, ids)
    notes = []
    for sid in ids:
        remaining = course.absence_limit - counts.get(sid, (0, 0))[1]
        kind = {1: notify.Kind.ABSENCE_ONE_LEFT, -1: notify.Kind.ABSENCE_EXCEEDED}.get(remaining)
        if kind is not None:
            notes.append(
                notify.Note(sid, kind, {"course": course.code}, {"course_id": str(course.id)})
            )
    return notes


# --- Öğrenci ------------------------------------------------------------------------


MyRow = Row[Enrollment, Section, Course, User]


async def _my_rows(
    db: AsyncSession, student: User, course_id: int | None = None
) -> Sequence[MyRow]:
    term = await require_active_term(db)
    query = (
        select(Enrollment, Section, Course, User)
        .join(Section, Section.id == Enrollment.section_id)
        .join(Course, Course.id == Enrollment.course_id)
        .join(User, User.id == Course.teacher_id)  # dersin öğretmeni
        .where(
            Enrollment.student_id == student.id,
            Enrollment.left_at.is_(None),
            Course.term_id == term.id,
        )
        .order_by(Course.code)
    )
    if course_id is not None:
        query = query.where(Course.id == course_id)
    return (await db.execute(query)).all()


async def _my_course(db: AsyncSession, student: User, row: MyRow) -> MyCourseAttendance:
    enrollment, section, course, teacher = row
    present, absent = (await course_counts(db, course.id, [student.id])).get(student.id, (0, 0))
    return MyCourseAttendance(
        enrollment_id=enrollment.id,
        course_id=course.id,
        course_code=course.code,
        course_name=course.name,
        section_id=section.id,
        section_name=section.name,
        teacher_name=f"{teacher.first_name} {teacher.last_name}",
        absence_limit=course.absence_limit,
        summary=summarize(course.absence_limit, present, absent),
    )


async def my_attendance(db: AsyncSession, student: User) -> list[MyCourseAttendance]:
    return [await _my_course(db, student, row) for row in await _my_rows(db, student)]


async def my_history(db: AsyncSession, student: User) -> list[AttendanceHistoryItem]:
    """Aktif dönemdeki tüm kayıtlı oturumlar (yeni önce): öğrencinin takvim görünümü.
    Ayrıldığı derslerin geçmişi de dahildir (kayıt orada kalır)."""
    term = await require_active_term(db)
    rows = await db.execute(
        select(AttendanceSession.id, AttendanceSession.started_at, AttendanceRecord, Course)
        .join(AttendanceRecord, AttendanceRecord.session_id == AttendanceSession.id)
        .join(Section, Section.id == AttendanceSession.section_id)
        .join(Course, Course.id == Section.course_id)
        .where(AttendanceRecord.student_id == student.id, Course.term_id == term.id)
        .order_by(AttendanceSession.started_at.desc())
    )
    return [
        AttendanceHistoryItem(
            session_id=sid,
            course_id=course.id,
            course_code=course.code,
            course_name=course.name,
            started_at=at,
            status=record.status,
            source=record.source,
        )
        for sid, at, record, course in rows
    ]


async def my_course_attendance(
    db: AsyncSession, student: User, course_id: int
) -> MyCourseAttendanceDetail:
    rows = await _my_rows(db, student, course_id)
    if not rows:
        raise AppError(404, "NOT_FOUND")
    summary = await _my_course(db, student, rows[0])
    records = await db.execute(
        select(AttendanceSession.id, AttendanceSession.started_at, AttendanceRecord)
        .join(AttendanceRecord, AttendanceRecord.session_id == AttendanceSession.id)
        .join(Section, Section.id == AttendanceSession.section_id)
        .where(Section.course_id == course_id, AttendanceRecord.student_id == student.id)
        .order_by(AttendanceSession.started_at.desc())
    )
    return MyCourseAttendanceDetail(
        **summary.model_dump(),
        sessions=[
            MySessionRecord(session_id=sid, started_at=at, status=r.status, source=r.source)
            for sid, at, r in records
        ],
    )


# --- Öğretmen: oturum yoklama listesi ve düzeltme ------------------------------------


async def _last_edits(db: AsyncSession, record_ids: list[int]) -> dict[int, tuple[datetime, str]]:
    if not record_ids:
        return {}
    rows = await db.execute(
        select(
            AttendanceAudit.record_id, AttendanceAudit.changed_at, User.first_name, User.last_name
        )
        .join(User, User.id == AttendanceAudit.changed_by)
        .where(AttendanceAudit.record_id.in_(record_ids))
        .ext(distinct_on(AttendanceAudit.record_id))
        .order_by(
            AttendanceAudit.record_id, AttendanceAudit.changed_at.desc(), AttendanceAudit.id.desc()
        )
    )
    return {rid: (at, f"{fn} {ln}") for rid, at, fn, ln in rows}


def _entry(
    student: User, record: AttendanceRecord | None, edit: tuple[datetime, str] | None
) -> SessionRosterEntry:
    return SessionRosterEntry(
        record_id=record.id if record else None,
        student=StudentBrief.model_validate(student, from_attributes=True),
        status=record.status if record else None,
        source=record.source if record else None,
        scanned_at=record.scanned_at if record else None,
        edited_at=edit[0] if edit else None,
        edited_by_name=edit[1] if edit else None,
    )


async def session_roster(db: AsyncSession, session: AttendanceSession) -> list[SessionRosterEntry]:
    """Kaydı olan herkes + (açık oturumda) henüz okutmamış kayıtlı öğrenciler."""
    rows = list(
        await db.execute(
            select(AttendanceRecord, User)
            .join(User, User.id == AttendanceRecord.student_id)
            .where(AttendanceRecord.session_id == session.id)
        )
    )
    entries: list[tuple[User, AttendanceRecord | None]] = [(u, r) for r, u in rows]
    if session.status is SessionStatus.OPEN:
        seen = {u.id for u, _ in entries}
        pending = await db.scalars(
            select(User)
            .join(Enrollment, Enrollment.student_id == User.id)
            .where(Enrollment.section_id == session.section_id, Enrollment.left_at.is_(None))
        )
        entries += [(u, None) for u in pending if u.id not in seen]
    edits = await _last_edits(db, [r.id for _, r in entries if r is not None])
    entries.sort(key=lambda e: (e[0].last_name, e[0].first_name))
    return [_entry(u, r, edits.get(r.id) if r else None) for u, r in entries]


async def update_record(
    db: AsyncSession, teacher: User, record_id: int, status: AttendanceStatus
) -> SessionRosterEntry:
    """Durumu elle değiştir; her değişiklik audit'e yazılır (FR-72)."""
    row = (
        await db.execute(
            select(AttendanceRecord, User)
            .join(User, User.id == AttendanceRecord.student_id)
            .join(AttendanceSession, AttendanceSession.id == AttendanceRecord.session_id)
            .join(Section, Section.id == AttendanceSession.section_id)
            .join(Course, Course.id == Section.course_id)
            .where(AttendanceRecord.id == record_id, Course.teacher_id == teacher.id)
            .with_for_update(of=AttendanceRecord)
        )
    ).one_or_none()
    if row is None:
        raise AppError(404, "NOT_FOUND")
    record, student = row
    if record.status is not status:
        db.add(
            AttendanceAudit(
                record_id=record.id,
                changed_by=teacher.id,
                old_status=record.status,
                new_status=status,
                changed_at=datetime.now(UTC),
            )
        )
        record.status = status
        record.source = RecordSource.MANUAL
        await db.commit()
        if status is AttendanceStatus.ABSENT:
            course_id = await db.scalar(
                select(Section.course_id)
                .join(AttendanceSession, AttendanceSession.section_id == Section.id)
                .where(AttendanceSession.id == record.session_id)
            )
            if course_id is not None:
                notify.enqueue(db, await absence_alerts(db, course_id, [student.id]))
    edits = await _last_edits(db, [record.id])
    return _entry(student, record, edits.get(record.id))

"""Yoklama oturumu yaşam döngüsü ve QR okutma (FR-50 … FR-63, PLAN.md §5.3)."""

import base64
import secrets
from datetime import datetime, timedelta

from sqlalchemy import exists, func, literal, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker
from sqlalchemy.orm import selectinload

from app.core.errors import AppError
from app.models import (
    AttendanceRecord,
    AttendanceSession,
    AttendanceStatus,
    Course,
    Device,
    Enrollment,
    RecordSource,
    ScanAttempt,
    Section,
    SessionStatus,
    Term,
    User,
)
from app.schemas.attendance import (
    ActiveSession,
    Participant,
    ScanResult,
    SessionCandidate,
    SessionDetail,
    SessionSummary,
    StartSessionRequest,
    SuggestResponse,
)
from app.services import notify, qr_token
from app.services.absence import absence_alerts, course_counts
from app.services.live import hub
from app.services.schedule_match import matching_slots, slot_for_section


def _not_found() -> AppError:
    return AppError(404, "NOT_FOUND")


def _is_open(session: AttendanceSession, now: datetime) -> bool:
    return session.status is SessionStatus.OPEN and now < session.ends_at


# --- Okuma ---------------------------------------------------------------------------


LOAD_COURSE = selectinload(AttendanceSession.section).selectinload(Section.course)


async def _counts(db: AsyncSession, session: AttendanceSession) -> tuple[int, int]:
    """(katılan, toplam). Açıkken toplam = şubenin şu anki öğrencileri; kapanınca kayıt sayısı."""
    present = await db.scalar(
        select(func.count()).where(
            AttendanceRecord.session_id == session.id,
            AttendanceRecord.status == AttendanceStatus.PRESENT,
        )
    )
    if session.status is SessionStatus.CLOSED:
        total = await db.scalar(
            select(func.count()).where(AttendanceRecord.session_id == session.id)
        )
    else:
        total = await db.scalar(
            select(func.count()).where(
                Enrollment.section_id == session.section_id, Enrollment.left_at.is_(None)
            )
        )
    return int(present or 0), int(total or 0)


async def summary(db: AsyncSession, session: AttendanceSession) -> SessionSummary:
    present, total = await _counts(db, session)
    course = session.section.course
    return SessionSummary(
        id=session.id,
        section_id=session.section_id,
        course_id=course.id,
        course_code=course.code,
        course_name=course.name,
        section_name=session.section.name,
        status=session.status,
        started_at=session.started_at,
        ends_at=session.ends_at,
        closed_at=session.closed_at,
        present_count=present,
        total_count=total,
    )


async def participants(db: AsyncSession, session_id: int) -> list[Participant]:
    rows = await db.execute(
        select(AttendanceRecord, User)
        .join(User, User.id == AttendanceRecord.student_id)
        .where(
            AttendanceRecord.session_id == session_id,
            AttendanceRecord.status == AttendanceStatus.PRESENT,
        )
        .order_by(AttendanceRecord.scanned_at.desc().nulls_last(), User.last_name)
    )
    return [
        Participant(
            student_id=u.id,
            first_name=u.first_name,
            last_name=u.last_name,
            student_no=u.student_no,
            scanned_at=r.scanned_at,
        )
        for r, u in rows
    ]


async def detail(db: AsyncSession, session: AttendanceSession, now: datetime) -> SessionDetail:
    secret = (
        base64.urlsafe_b64encode(session.session_secret).decode()
        if _is_open(session, now)
        else None
    )
    return SessionDetail(
        **(await summary(db, session)).model_dump(),
        participants=await participants(db, session.id),
        server_time=now,
        session_secret=secret,
    )


async def own_session(
    db: AsyncSession, teacher: User, session_id: int, *, lock: bool = False
) -> AttendanceSession:
    query = (
        select(AttendanceSession)
        .join(Section, Section.id == AttendanceSession.section_id)
        .join(Course, Course.id == Section.course_id)
        .where(AttendanceSession.id == session_id, Course.teacher_id == teacher.id)
        .options(LOAD_COURSE)
    )
    if lock:
        query = query.with_for_update(of=AttendanceSession)
    session = await db.scalar(query)
    if session is None:
        raise _not_found()
    return session


async def open_sessions_of(db: AsyncSession, teacher: User) -> list[AttendanceSession]:
    return list(
        await db.scalars(
            select(AttendanceSession)
            .join(Section, Section.id == AttendanceSession.section_id)
            .join(Course, Course.id == Section.course_id)
            .where(
                Course.teacher_id == teacher.id,
                AttendanceSession.status == SessionStatus.OPEN,
            )
            .options(LOAD_COURSE)
            .order_by(AttendanceSession.started_at.desc())
        )
    )


async def suggest(db: AsyncSession, teacher: User, now: datetime) -> SuggestResponse:
    matches = [
        SessionCandidate(
            section_id=m.section.id,
            slot_id=m.slot.id,
            course_id=m.course.id,
            course_code=m.course.code,
            course_name=m.course.name,
            section_name=m.section.name,
            classroom=m.section.classroom,
            weekday=m.slot.weekday,
            start_time=m.slot.start_time,
            end_time=m.slot.end_time,
        )
        for m in await matching_slots(db, teacher, now)
    ]
    open_sessions = [
        await summary(db, s) for s in await open_sessions_of(db, teacher) if _is_open(s, now)
    ]
    return SuggestResponse(matches=matches, open_sessions=open_sessions)


async def section_sessions(
    db: AsyncSession, teacher: User, section_id: int
) -> list[SessionSummary]:
    owned = await db.scalar(
        select(Section.id)
        .join(Course)
        .where(Section.id == section_id, Course.teacher_id == teacher.id)
    )
    if owned is None:
        raise _not_found()
    sessions = await db.scalars(
        select(AttendanceSession)
        .where(AttendanceSession.section_id == section_id)
        .options(LOAD_COURSE)
        .order_by(AttendanceSession.started_at.desc())
    )
    return [await summary(db, s) for s in sessions]


# --- Başlatma / kapatma -------------------------------------------------------------


async def start(
    db: AsyncSession, teacher: User, body: StartSessionRequest, now: datetime
) -> SessionDetail:
    section = await db.scalar(
        select(Section)
        .join(Course)
        .join(Term)
        .where(
            Section.id == body.section_id,
            Course.teacher_id == teacher.id,
            Term.is_active,
            ~Course.is_archived,
            ~Section.is_archived,
        )
    )
    if section is None:
        raise _not_found()

    existing = await db.scalar(
        select(AttendanceSession)
        .where(
            AttendanceSession.section_id == section.id,
            AttendanceSession.status == SessionStatus.OPEN,
        )
        .with_for_update()
    )
    if existing is not None:
        if _is_open(existing, now):
            raise AppError(
                409,
                "SESSION_ALREADY_OPEN",
                "Bu şube için açık bir yoklama var",
                {"session_id": existing.id},
            )
        await _close(db, existing, now)  # süresi dolmuş ama henüz kapanmamış

    slot = await slot_for_section(db, teacher, section.id, now)
    session = AttendanceSession(
        section_id=section.id,
        slot_id=slot.id if slot else None,
        started_by=teacher.id,
        session_secret=secrets.token_bytes(32),
        started_at=now,
        ends_at=now + timedelta(minutes=body.duration_min),
    )
    db.add(session)
    try:
        await db.commit()
    except IntegrityError as exc:  # aynı anda iki başlatma
        await db.rollback()
        raise AppError(409, "SESSION_ALREADY_OPEN", "Bu şube için açık bir yoklama var") from exc
    result = await detail(db, await own_session(db, teacher, session.id), now)
    students = await db.scalars(
        select(Enrollment.student_id).where(
            Enrollment.section_id == section.id, Enrollment.left_at.is_(None)
        )
    )
    notify.enqueue(
        db,
        [
            notify.Note(
                sid,
                notify.Kind.SESSION_STARTED,
                {"course": result.course_code},
                {"session_id": str(session.id)},
            )
            for sid in students
        ],
    )
    return result


async def _close(db: AsyncSession, session: AttendanceSession, now: datetime) -> list[int]:
    """Kapat + katılmayanları "Gelmedi" yaz (§5.3); "Gelmedi" yazılanları döner.
    Çağıran commit eder."""
    session.status = SessionStatus.CLOSED
    # Arka plan görevi geç kapatsa da oturum, süresinin dolduğu anda bitmiş sayılır.
    session.closed_at = min(now, session.ends_at)
    absent = select(
        literal(session.id),
        Enrollment.student_id,
        literal(AttendanceStatus.ABSENT, AttendanceRecord.status.type),
        literal(RecordSource.AUTO, AttendanceRecord.source.type),
    ).where(Enrollment.section_id == session.section_id, Enrollment.left_at.is_(None))
    marked = await db.scalars(
        insert(AttendanceRecord)
        .from_select(["session_id", "student_id", "status", "source"], absent)
        .on_conflict_do_nothing(index_elements=["session_id", "student_id"])
        .returning(AttendanceRecord.student_id)
    )
    return list(marked)


async def close(db: AsyncSession, teacher: User, session_id: int, now: datetime) -> SessionDetail:
    session = await own_session(db, teacher, session_id, lock=True)
    if session.status is SessionStatus.OPEN:
        absent = await _close(db, session, now)
        await db.commit()
        await _broadcast_closed(db, session)
        notify.enqueue(db, await absence_alerts(db, session.section.course_id, absent))
    return await detail(db, session, now)


async def close_expired(factory: async_sessionmaker[AsyncSession], now: datetime) -> int:
    """Arka plan görevi: süresi dolan açık oturumları kapatır. Kapatılan sayısını döner."""
    async with factory() as db:
        expired = list(
            await db.scalars(
                select(AttendanceSession)
                .where(
                    AttendanceSession.status == SessionStatus.OPEN,
                    AttendanceSession.ends_at <= now,
                )
                .options(LOAD_COURSE)
                .with_for_update(skip_locked=True)
            )
        )
        absent = [await _close(db, session, now) for session in expired]
        await db.commit()
        for session, students in zip(expired, absent, strict=True):
            await _broadcast_closed(db, session)
            notify.enqueue(db, await absence_alerts(db, session.section.course_id, students))
        return len(expired)


async def _broadcast_closed(db: AsyncSession, session: AttendanceSession) -> None:
    if hub.listeners(session.id):
        present, total = await _counts(db, session)
        await hub.broadcast(
            session.id, {"type": "closed", "present_count": present, "total_count": total}
        )


# Bir oturum en fazla bu kadar sürebilir (uzatmalar dahil).
MAX_SESSION_DURATION = timedelta(hours=4)


async def _open_own_session(
    db: AsyncSession, teacher: User, session_id: int, now: datetime
) -> AttendanceSession:
    session = await own_session(db, teacher, session_id, lock=True)
    if not _is_open(session, now):
        raise AppError(409, "SESSION_CLOSED", "Bu yoklama kapandı")
    return session


async def extend(
    db: AsyncSession, teacher: User, session_id: int, minutes: int, now: datetime
) -> SessionDetail:
    """Açık yoklamanın süresini uzatır (QR ekranındaki "Süreyi uzat")."""
    session = await _open_own_session(db, teacher, session_id, now)
    ends_at = session.ends_at + timedelta(minutes=minutes)
    if ends_at - session.started_at > MAX_SESSION_DURATION:
        raise AppError(
            409, "SESSION_TOO_LONG", "Yoklama en fazla 4 saat sürebilir", {"max_minutes": 240}
        )
    session.ends_at = ends_at
    await db.commit()
    if hub.listeners(session.id):
        await hub.broadcast(session.id, {"type": "extended", "ends_at": ends_at.isoformat()})
    return await detail(db, session, now)


async def mark_present(
    db: AsyncSession, teacher: User, session_id: int, student_id: int, now: datetime
) -> Participant:
    """Yoklama sürerken öğretmen öğrenciyi elle "Geldi" işaretler (ör. telefonu yanında yok).

    Kayıt `manual` kaynaklıdır; canlı ekrana okutma gibi düşer.
    """
    session = await _open_own_session(db, teacher, session_id, now)
    student = await db.scalar(
        select(User)
        .join(Enrollment, Enrollment.student_id == User.id)
        .where(
            User.id == student_id,
            Enrollment.section_id == session.section_id,
            Enrollment.left_at.is_(None),
        )
    )
    if student is None:
        raise AppError(404, "NOT_ENROLLED", "Öğrenci bu şubeye kayıtlı değil")
    record_id = await db.scalar(
        insert(AttendanceRecord)
        .values(
            session_id=session.id,
            student_id=student.id,
            status=AttendanceStatus.PRESENT,
            source=RecordSource.MANUAL,
            scanned_at=now,
        )
        .on_conflict_do_nothing(index_elements=["session_id", "student_id"])
        .returning(AttendanceRecord.id)
    )
    if record_id is None:
        raise AppError(409, "ALREADY_MARKED", "Öğrenci bu yoklamaya zaten katıldı")
    await db.commit()
    participant = Participant(
        student_id=student.id,
        first_name=student.first_name,
        last_name=student.last_name,
        student_no=student.student_no,
        scanned_at=now,
    )
    if hub.listeners(session.id):
        present, total = await _counts(db, session)
        await hub.broadcast(
            session.id,
            {
                "type": "scan",
                "present_count": present,
                "total_count": total,
                "participant": participant.model_dump(mode="json"),
            },
        )
    return participant


# --- Öğrenci ------------------------------------------------------------------------


async def scan(
    db: AsyncSession, student: User, device: Device | None, raw: str, now: datetime
) -> ScanResult:
    """FR-61 kontrol zinciri. 1-2 (JWT, cihaz) korumalı istek bağımlılığında yapılır."""
    payload = qr_token.parse(raw)

    # Kapanışla yarışmasın: kapanış FOR UPDATE alır, okutmalar paylaşımlı kilitle bekler.
    session = await db.scalar(
        select(AttendanceSession)
        .where(AttendanceSession.id == payload.session_id)
        .options(LOAD_COURSE)
        .with_for_update(read=True, of=AttendanceSession)
    )
    if session is None:
        raise AppError(400, "QR_INVALID", "Geçersiz QR kodu")
    qr_token.verify(session.session_secret, payload, now.timestamp())  # 3

    if not _is_open(session, now):  # 4
        raise AppError(409, "SESSION_CLOSED", "Bu yoklama kapandı")

    course = session.section.course
    enrollment = await db.scalar(  # 5
        select(Enrollment).where(
            Enrollment.course_id == course.id,
            Enrollment.student_id == student.id,
            Enrollment.left_at.is_(None),
        )
    )
    enrolled_now, backfilled = False, []
    if enrollment is None:
        backfilled = await _auto_enroll(db, student, session)
        enrolled_now = True
    elif enrollment.section_id != session.section_id:
        raise AppError(
            409,
            "OTHER_SECTION",
            "Bu derste başka bir şubeye kayıtlısın",
            {"section_id": enrollment.section_id},
        )

    record_id = await db.scalar(  # 6 (idempotent)
        insert(AttendanceRecord)
        .values(
            session_id=session.id,
            student_id=student.id,
            status=AttendanceStatus.PRESENT,
            source=RecordSource.QR,
            scanned_at=now,
            device_id=device.id if device else None,
        )
        .on_conflict_do_nothing(index_elements=["session_id", "student_id"])
        .returning(AttendanceRecord.id)
    )
    if record_id is None:
        raise AppError(409, "ALREADY_MARKED", "Bu yoklamaya zaten katıldın")
    db.add(
        ScanAttempt(
            session_id=session.id,
            student_id=student.id,
            device_id=device.id if device else None,
            result_code="OK",
        )
    )
    await db.commit()
    if backfilled:
        notify.enqueue(db, await _backfill_alerts(db, course, student.id))

    if hub.listeners(session.id):
        present, total = await _counts(db, session)
        await hub.broadcast(
            session.id,
            {
                "type": "scan",
                "present_count": present,
                "total_count": total,
                "participant": Participant(
                    student_id=student.id,
                    first_name=student.first_name,
                    last_name=student.last_name,
                    student_no=student.student_no,
                    scanned_at=now,
                ).model_dump(mode="json"),
            },
        )
    return ScanResult(
        session_id=session.id,
        course_code=course.code,
        course_name=course.name,
        section_name=session.section.name,
        scanned_at=now,
        enrolled=enrolled_now,
        backfilled_absences=len(backfilled),
    )


async def _auto_enroll(db: AsyncSession, student: User, session: AttendanceSession) -> list[int]:
    """Kayıtlı olmayan öğrenciyi QR'ın şubesine kaydeder; şubenin geçmiş (kapanmış)
    oturumlarına "Gelmedi" yazar ve yazılan oturumları döner. Çağıran commit eder."""
    section, course = session.section, session.section.course
    term_active = await db.scalar(select(Term.is_active).where(Term.id == course.term_id))
    if not course.qr_auto_enroll or course.is_archived or section.is_archived or not term_active:
        raise AppError(403, "NOT_ENROLLED", "Bu derse kayıtlı değilsin")

    try:
        async with db.begin_nested():
            db.add(Enrollment(student_id=student.id, section_id=section.id, course_id=course.id))
    except IntegrityError as exc:  # aynı anda başka yoldan kaydolduysa
        raise AppError(409, "OTHER_SECTION", "Bu derste başka bir şubeye kayıtlısın") from exc

    past = select(
        AttendanceSession.id,
        literal(student.id),
        literal(AttendanceStatus.ABSENT, AttendanceRecord.status.type),
        literal(RecordSource.AUTO, AttendanceRecord.source.type),
    ).where(
        AttendanceSession.section_id == section.id,
        AttendanceSession.status == SessionStatus.CLOSED,
    )
    return list(
        await db.scalars(
            insert(AttendanceRecord)
            .from_select(["session_id", "student_id", "status", "source"], past)
            .on_conflict_do_nothing(index_elements=["session_id", "student_id"])
            .returning(AttendanceRecord.session_id)
        )
    )


async def _backfill_alerts(db: AsyncSession, course: Course, student_id: int) -> list[notify.Note]:
    """Geriye dönük devamsızlıklar eşikleri tek seferde atlayabilir: son duruma göre uyar."""
    if course.absence_limit is None:
        return []
    counts = await course_counts(db, course.id, [student_id])
    remaining = course.absence_limit - counts.get(student_id, (0, 0))[1]
    if remaining == 1:
        kind = notify.Kind.ABSENCE_ONE_LEFT
    elif remaining < 0:
        kind = notify.Kind.ABSENCE_EXCEEDED
    else:
        return []
    return [notify.Note(student_id, kind, {"course": course.code}, {"course_id": str(course.id)})]


async def record_failed_attempt(
    db: AsyncSession, student: User, device: Device | None, raw: str, code: str
) -> None:
    # rollback ORM nesnelerini geçersiz kılar: kimlikleri önce al.
    student_id, device_id = student.id, device.id if device else None
    await db.rollback()
    try:
        session_id: int | None = qr_token.parse(raw).session_id
    except AppError:
        session_id = None
    if session_id is not None and await db.get(AttendanceSession, session_id) is None:
        session_id = None
    db.add(
        ScanAttempt(
            session_id=session_id, student_id=student_id, device_id=device_id, result_code=code
        )
    )
    await db.commit()


async def active_for_student(
    db: AsyncSession, student: User, now: datetime
) -> ActiveSession | None:
    """Kayıtlı olduğu bir şubede açık yoklama var mı? ("Yoklamaya Katıl" düğmesi)"""
    session = await db.scalar(
        select(AttendanceSession)
        .join(Enrollment, Enrollment.section_id == AttendanceSession.section_id)
        .where(
            Enrollment.student_id == student.id,
            Enrollment.left_at.is_(None),
            AttendanceSession.status == SessionStatus.OPEN,
            AttendanceSession.ends_at > now,
        )
        .options(LOAD_COURSE)
        .order_by(AttendanceSession.started_at.desc())
        .limit(1)
    )
    if session is None:
        return None
    marked = await db.scalar(
        select(
            exists().where(
                AttendanceRecord.session_id == session.id,
                AttendanceRecord.student_id == student.id,
            )
        )
    )
    course = session.section.course
    return ActiveSession(
        session_id=session.id,
        course_code=course.code,
        course_name=course.name,
        section_name=session.section.name,
        ends_at=session.ends_at,
        already_marked=bool(marked),
    )

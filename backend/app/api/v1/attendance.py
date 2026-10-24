from datetime import datetime
from typing import Annotated

from fastapi import APIRouter, Depends, status

from app.core.clock import utcnow
from app.core.config import get_settings
from app.core.deps import DbSession, Session, Student, Teacher
from app.core.errors import AppError
from app.core.rate_limit import limiter
from app.schemas.absence import RecordUpdate, SessionRosterEntry
from app.schemas.attendance import (
    ActiveSession,
    ExtendSessionRequest,
    MarkPresentRequest,
    Participant,
    ScanRequest,
    ScanResult,
    SessionDetail,
    SessionSummary,
    StartSessionRequest,
    SuggestResponse,
)
from app.services import absence, attendance

router = APIRouter(tags=["attendance"])

Now = Annotated[datetime, Depends(utcnow)]


@router.get("/admin/sessions/suggest")
async def suggest(db: DbSession, teacher: Teacher, now: Now) -> SuggestResponse:
    return await attendance.suggest(db, teacher, now)


@router.post("/admin/sessions", status_code=status.HTTP_201_CREATED)
async def start_session(
    body: StartSessionRequest, db: DbSession, teacher: Teacher, now: Now
) -> SessionDetail:
    return await attendance.start(db, teacher, body, now)


@router.get("/admin/sessions/{session_id}")
async def get_session(session_id: int, db: DbSession, teacher: Teacher, now: Now) -> SessionDetail:
    session = await attendance.own_session(db, teacher, session_id)
    return await attendance.detail(db, session, now)


@router.post("/admin/sessions/{session_id}/close")
async def close_session(
    session_id: int, db: DbSession, teacher: Teacher, now: Now
) -> SessionDetail:
    return await attendance.close(db, teacher, session_id, now)


@router.post("/admin/sessions/{session_id}/extend")
async def extend_session(
    session_id: int, body: ExtendSessionRequest, db: DbSession, teacher: Teacher, now: Now
) -> SessionDetail:
    """Açık yoklamanın süresini uzatır (toplam en fazla 4 saat)."""
    return await attendance.extend(db, teacher, session_id, body.minutes, now)


@router.post("/admin/sessions/{session_id}/mark-present")
async def mark_present(
    session_id: int, body: MarkPresentRequest, db: DbSession, teacher: Teacher, now: Now
) -> Participant:
    """Yoklama sürerken öğrenciyi elle "Geldi" işaretle."""
    return await attendance.mark_present(db, teacher, session_id, body.student_id, now)


@router.get("/admin/sessions/{session_id}/records")
async def session_records(
    session_id: int, db: DbSession, teacher: Teacher
) -> list[SessionRosterEntry]:
    """Oturumdaki tüm öğrenciler ve durumları (Oturum Detayı ekranı)."""
    session = await attendance.own_session(db, teacher, session_id)
    return await absence.session_roster(db, session)


@router.patch("/admin/records/{record_id}")
async def update_record(
    record_id: int, body: RecordUpdate, db: DbSession, teacher: Teacher
) -> SessionRosterEntry:
    """Geldi ↔ Gelmedi; audit log'a yazılır (FR-72)."""
    return await absence.update_record(db, teacher, record_id, body.status)


@router.get("/admin/sections/{section_id}/sessions")
async def section_sessions(
    section_id: int, db: DbSession, teacher: Teacher
) -> list[SessionSummary]:
    return await attendance.section_sessions(db, teacher, section_id)


@router.post("/attendance/scan")
async def scan(
    body: ScanRequest, db: DbSession, session: Session, _: Student, now: Now
) -> ScanResult:
    """1. JWT, 2. bağlı cihaz (bağımlılıklarda) → 3-6 serviste."""
    limiter.hit(f"scan:{session.user.id}", get_settings().scan_limit_per_user, 60)
    try:
        return await attendance.scan(db, session.user, session.device, body.qr_payload, now)
    except AppError as exc:
        await attendance.record_failed_attempt(
            db, session.user, session.device, body.qr_payload, exc.code
        )
        raise


@router.get("/me/active-session")
async def active_session(db: DbSession, student: Student, now: Now) -> ActiveSession | None:
    return await attendance.active_for_student(db, student, now)

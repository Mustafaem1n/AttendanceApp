from datetime import datetime, time
from typing import Annotated

from pydantic import BaseModel, Field

from app.models import SessionStatus


class SessionCandidate(BaseModel):
    """Şu anki saate uyan ders (FR-50)."""

    section_id: int
    slot_id: int
    course_id: int
    course_code: str
    course_name: str
    section_name: str | None
    classroom: str | None
    weekday: int
    start_time: time
    end_time: time


class SessionSummary(BaseModel):
    id: int
    section_id: int
    course_id: int
    course_code: str
    course_name: str
    section_name: str | None
    status: SessionStatus
    started_at: datetime
    ends_at: datetime
    closed_at: datetime | None
    present_count: int
    total_count: int


class SuggestResponse(BaseModel):
    matches: list[SessionCandidate]
    # Öğretmenin hâlâ açık yoklaması varsa QR ekranına geri dönebilsin.
    open_sessions: list[SessionSummary]


class ExtendSessionRequest(BaseModel):
    minutes: Annotated[int, Field(ge=1, le=60)]


class MarkPresentRequest(BaseModel):
    student_id: int


class StartSessionRequest(BaseModel):
    section_id: int
    duration_min: Annotated[int, Field(ge=1, le=180)]


class Participant(BaseModel):
    student_id: int
    first_name: str
    last_name: str
    student_no: str | None
    scanned_at: datetime | None


class SessionDetail(SessionSummary):
    participants: list[Participant]
    # İstemci saat farkını düzeltir: offset = server_time - yerel saat (§5.1 madde 4).
    server_time: datetime
    # base64url; yalnızca açık oturumda ve oturumun öğretmenine verilir.
    session_secret: str | None


class ScanRequest(BaseModel):
    qr_payload: Annotated[str, Field(min_length=1, max_length=200)]


class ScanResult(BaseModel):
    session_id: int
    course_code: str
    course_name: str
    section_name: str | None
    scanned_at: datetime
    # QR ile derse yeni kaydedildiyse true; geçmiş oturumlar için yazılan "Gelmedi" sayısı.
    enrolled: bool = False
    backfilled_absences: int = 0


class ActiveSession(BaseModel):
    session_id: int
    course_code: str
    course_name: str
    section_name: str | None
    ends_at: datetime
    already_marked: bool

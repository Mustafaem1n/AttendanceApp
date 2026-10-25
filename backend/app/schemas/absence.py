from datetime import datetime
from enum import StrEnum

from pydantic import BaseModel

from app.models import AttendanceStatus, RecordSource
from app.schemas.common import StudentBrief


class AbsenceLevel(StrEnum):
    """FR-81 bar rengi."""

    GREEN = "green"  # sınırın < %50'si
    YELLOW = "yellow"  # %50 - %99
    RED = "red"  # sınıra ulaşıldı / aşıldı


class AbsenceSummary(BaseModel):
    """Öğretmen yoklama açtıkça kümülatif artar: her oturum 1 sayılır (FR-80)."""

    held_sessions: int  # öğrencinin kaydı olan (açılmış) oturumlar
    present: int
    absent: int
    absence_limit: int | None  # dersin devamsızlık hakkı; None = sınır yok
    remaining: int | None  # kalan hak; sınır aşıldıysa negatif, sınır yoksa None
    level: AbsenceLevel | None  # sınır yoksa renk yok


class MyCourseAttendance(BaseModel):
    enrollment_id: int
    course_id: int
    course_code: str
    course_name: str
    section_id: int
    section_name: str | None
    teacher_name: str
    absence_limit: int | None
    summary: AbsenceSummary


class MySessionRecord(BaseModel):
    session_id: int
    started_at: datetime
    status: AttendanceStatus
    source: RecordSource


class AttendanceHistoryItem(BaseModel):
    """Öğrencinin aktif dönemdeki bir oturum kaydı (takvim görünümü)."""

    session_id: int
    course_id: int
    course_code: str
    course_name: str
    started_at: datetime
    status: AttendanceStatus
    source: RecordSource


class MyCourseAttendanceDetail(MyCourseAttendance):
    sessions: list[MySessionRecord]


class SessionRosterEntry(BaseModel):
    """Oturumdaki bir öğrenci. Açık oturumda henüz okutmayanların kaydı yoktur."""

    record_id: int | None
    student: StudentBrief
    status: AttendanceStatus | None
    source: RecordSource | None
    scanned_at: datetime | None
    edited_at: datetime | None
    edited_by_name: str | None


class RecordUpdate(BaseModel):
    status: AttendanceStatus

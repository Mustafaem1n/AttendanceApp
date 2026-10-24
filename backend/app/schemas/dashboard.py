from pydantic import BaseModel

from app.schemas.absence import AbsenceSummary
from app.schemas.attendance import SessionSummary
from app.schemas.common import StudentBrief
from app.schemas.courses import TermOut


class AtRiskStudent(BaseModel):
    """Devamsızlığı olan ve hakkı 1 kalan, biten veya aşılan öğrenci (hak tanımlı derslerde)."""

    student: StudentBrief
    course_id: int
    course_code: str
    section_id: int
    section_name: str | None
    summary: AbsenceSummary


class TeacherDashboard(BaseModel):
    open_sessions: list[SessionSummary]
    recent_sessions: list[SessionSummary]  # en yeni önce, en fazla 10
    at_risk: list[AtRiskStudent]  # en riskli önce


class SystemStats(BaseModel):
    active_term: TermOut | None
    teachers: int
    students: int
    disabled_accounts: int
    courses: int  # aktif dönemde
    sessions_today: int
    open_sessions: int
    pending_requests: int

from pydantic import BaseModel

from app.models import AttendanceStatus
from app.schemas.absence import AbsenceSummary


class MatrixColumn(BaseModel):
    session_id: int
    label: str  # "20.10.2026" (aynı gün birden fazlaysa saatle)


class MatrixCell(BaseModel):
    record_id: int | None  # None: öğrenci o oturumda o şubede değildi
    status: AttendanceStatus | None


class MatrixRow(BaseModel):
    student_id: int
    student_no: str
    name: str
    section: str
    cells: list[MatrixCell]
    summary: AbsenceSummary


class AttendanceMatrix(BaseModel):
    """Dışa aktarılan devam matrisinin ekrandaki hali (hücreye dokunarak düzeltilir)."""

    title: str
    columns: list[MatrixColumn]
    rows: list[MatrixRow]

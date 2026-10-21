import re
import unicodedata
from datetime import date
from enum import StrEnum
from urllib.parse import quote

from fastapi import APIRouter, Response

from app.core.deps import DbSession, Teacher
from app.services import export

router = APIRouter(prefix="/admin", tags=["export"])


class ExportFormat(StrEnum):
    CSV = "csv"
    XLSX = "xlsx"


_MEDIA = {
    ExportFormat.CSV: "text/csv; charset=utf-8",
    ExportFormat.XLSX: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
}


def _content_disposition(filename: str) -> str:
    """ASCII yedek ad + RFC 5987 UTF-8 ad (Türkçe karakterler korunur)."""
    ascii_name = unicodedata.normalize("NFKD", filename).encode("ascii", "ignore").decode()
    ascii_name = re.sub(r"[^A-Za-z0-9._-]+", "_", ascii_name)
    return f"attachment; filename=\"{ascii_name}\"; filename*=UTF-8''{quote(filename)}"


@router.get("/export")
async def export_attendance(
    course_id: int,
    db: DbSession,
    teacher: Teacher,
    section_id: int | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    format: ExportFormat = ExportFormat.XLSX,
) -> Response:
    """Ders (tüm şubeler) veya şube bazında devam matrisi (FR-90 … FR-94).

    Tarih aralığı verilmezse aktif dönemin tamamı.
    """
    matrix = await export.build_matrix(db, teacher, course_id, section_id, date_from, date_to)
    body = export.to_csv(matrix) if format is ExportFormat.CSV else export.to_xlsx(matrix)
    days = "_".join(d.isoformat() for d in (date_from, date_to) if d)
    filename = f"{matrix.title.replace(' ', '_')}{'_' + days if days else ''}.{format.value}"
    return Response(
        body,
        media_type=_MEDIA[format],
        headers={"Content-Disposition": _content_disposition(filename)},
    )

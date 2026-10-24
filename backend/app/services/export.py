"""Devam matrisi dışa aktarımı (FR-90 … FR-94).

Satırlar öğrenciler, sütunlar kapalı yoklama oturumları:

    Öğrenci No;Ad Soyad;Şube;01.10.2026;08.10.2026;Geldi;Gelmedi;Devamsızlık %
    2021001;Ali Yılmaz;1;+;-;1;1;50

`+` = Geldi, `-` = Gelmedi, boş = öğrenci o oturumda o şubede değildi.
"""

import csv
import io
from collections import Counter
from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta
from zoneinfo import ZoneInfo

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.models import (
    AttendanceRecord,
    AttendanceSession,
    AttendanceStatus,
    Course,
    Enrollment,
    Section,
    SessionStatus,
    Term,
    User,
)

PRESENT, ABSENT = "+", "-"
FIXED_HEADERS = ["Öğrenci No", "Ad Soyad", "Şube"]
TOTAL_HEADERS = ["Geldi", "Gelmedi", "Devamsızlık %"]


@dataclass
class Row:
    student_no: str
    name: str
    section: str
    cells: list[str]
    present: int = 0
    absent: int = 0
    # Ekranda gösterim/düzeltme için (dosyaya yazılmaz)
    student_id: int = 0
    record_ids: list[int | None] = field(default_factory=list)

    @property
    def absence_pct(self) -> int:
        held = self.present + self.absent
        return round(self.absent * 100 / held) if held else 0


@dataclass
class Matrix:
    title: str  # dosya adı / sayfa adı için: "MAT101" veya "MAT101 Şube 1"
    columns: list[str]
    rows: list[Row] = field(default_factory=list)
    session_ids: list[int] = field(default_factory=list)
    absence_limit: int | None = None

    @property
    def headers(self) -> list[str]:
        return [*FIXED_HEADERS, *self.columns, *TOTAL_HEADERS]

    def table(self) -> list[list[str | int]]:
        return [
            [r.student_no, r.name, r.section, *r.cells, r.present, r.absent, r.absence_pct]
            for r in self.rows
        ]


def _tz() -> ZoneInfo:
    return ZoneInfo(get_settings().timezone)


def _column_labels(starts: list[datetime]) -> list[str]:
    """Gün etiketi; aynı güne birden fazla oturum düştüyse saat de eklenir."""
    local = [s.astimezone(_tz()) for s in starts]
    days = Counter(d.date() for d in local)
    return [
        d.strftime("%d.%m.%Y %H:%M") if days[d.date()] > 1 else d.strftime("%d.%m.%Y")
        for d in local
    ]


async def build_matrix(
    db: AsyncSession,
    teacher: User,
    course_id: int,
    section_id: int | None,
    date_from: date | None,
    date_to: date | None,
) -> Matrix:
    row = (
        await db.execute(
            select(Course, Term)
            .join(Term, Term.id == Course.term_id)
            .where(Course.id == course_id, Course.teacher_id == teacher.id)
        )
    ).one_or_none()
    if row is None:
        raise AppError(404, "NOT_FOUND")
    course, term = row

    sections = {
        s.id: s for s in await db.scalars(select(Section).where(Section.course_id == course.id))
    }
    if section_id is not None and section_id not in sections:
        raise AppError(404, "NOT_FOUND")
    scope = [section_id] if section_id is not None else list(sections)

    # Varsayılan aralık: dönem başı → dönem sonu
    start_day, end_day = date_from or term.start_date, date_to or term.end_date
    if start_day > end_day:
        raise AppError(422, "INVALID_DATE_RANGE", "Başlangıç tarihi bitişten sonra olamaz")
    tz = _tz()
    start = datetime.combine(start_day, time.min, tz)
    end = datetime.combine(end_day + timedelta(days=1), time.min, tz)

    sessions = list(
        await db.scalars(
            select(AttendanceSession)
            .where(
                AttendanceSession.section_id.in_(scope),
                AttendanceSession.status == SessionStatus.CLOSED,
                AttendanceSession.started_at >= start,
                AttendanceSession.started_at < end,
            )
            .order_by(AttendanceSession.started_at, AttendanceSession.id)
        )
    )
    column = {s.id: i for i, s in enumerate(sessions)}

    records = (
        await db.execute(
            select(AttendanceRecord, AttendanceSession.section_id)
            .join(AttendanceSession, AttendanceSession.id == AttendanceRecord.session_id)
            .where(AttendanceRecord.session_id.in_(column))
        )
    ).all()

    # Öğrenciler: kapsamdaki şubelerin şu anki öğrencileri + aralıkta kaydı olanlar
    current = {
        e.student_id: e.section_id
        for e in await db.scalars(
            select(Enrollment).where(Enrollment.section_id.in_(scope), Enrollment.left_at.is_(None))
        )
    }
    last_section: dict[int, int] = {}
    for rec, rec_section_id in records:
        last_section[rec.student_id] = rec_section_id
    student_ids = set(current) | set(last_section)
    students = {u.id: u for u in await db.scalars(select(User).where(User.id.in_(student_ids)))}

    rows: dict[int, Row] = {}
    for sid, user in students.items():
        student_section = sections[current.get(sid) or last_section[sid]]
        rows[sid] = Row(
            student_no=user.student_no or "",
            name=f"{user.first_name} {user.last_name}",
            section=student_section.name or "",
            cells=[""] * len(sessions),
            student_id=sid,
            record_ids=[None] * len(sessions),
        )
    for rec, _ in records:
        r = rows[rec.student_id]
        r.record_ids[column[rec.session_id]] = rec.id
        if rec.status is AttendanceStatus.PRESENT:
            r.cells[column[rec.session_id]] = PRESENT
            r.present += 1
        else:
            r.cells[column[rec.session_id]] = ABSENT
            r.absent += 1

    title = course.code
    if section_id is not None and sections[section_id].name:
        title = f"{course.code} Şube {sections[section_id].name}"
    return Matrix(
        title=title,
        columns=_column_labels([s.started_at for s in sessions]),
        rows=sorted(rows.values(), key=lambda r: (r.section, r.student_no, r.name)),
        session_ids=[s.id for s in sessions],
        absence_limit=course.absence_limit,
    )


# --- Biçimler ------------------------------------------------------------------------

_FORMULA_PREFIXES = ("=", "+", "-", "@", "\t", "\r")


def _safe_text(value: str) -> str:
    """CSV/formül enjeksiyonu: kullanıcı metni formül gibi başlıyorsa metin olarak kalsın."""
    return "'" + value if value.startswith(_FORMULA_PREFIXES) else value


def to_csv(matrix: Matrix) -> bytes:
    """UTF-8 BOM + `;` ayraç: Excel Türkçe karakterleri doğru açar (FR-94)."""
    out = io.StringIO()
    writer = csv.writer(out, delimiter=";", lineterminator="\r\n")
    writer.writerow(matrix.headers)
    for r in matrix.rows:
        writer.writerow(
            [
                _safe_text(r.student_no),
                _safe_text(r.name),
                _safe_text(r.section),
                *r.cells,
                r.present,
                r.absent,
                r.absence_pct,
            ]
        )
    return "﻿".encode() + out.getvalue().encode("utf-8")


_HEADER_FILL = PatternFill("solid", fgColor="283593")
_PRESENT_FILL = PatternFill("solid", fgColor="C8E6C9")
_ABSENT_FILL = PatternFill("solid", fgColor="FFCDD2")


def to_xlsx(matrix: Matrix) -> bytes:
    wb = Workbook()
    ws = wb.active
    if ws is None:  # yeni çalışma kitabında her zaman bir sayfa vardır
        ws = wb.create_sheet()
    # Sayfa adı ≤ 31 karakter ve bazı karakterler yasak
    ws.title = "".join(c for c in matrix.title if c not in "[]:*?/\\")[:31] or "Yoklama"

    ws.append(matrix.headers)
    for cell in ws[1]:
        cell.font = Font(bold=True, color="FFFFFF")
        cell.fill = _HEADER_FILL
        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)

    first_session_col = len(FIXED_HEADERS) + 1
    for r_idx, values in enumerate(matrix.table(), start=2):
        for c_idx, value in enumerate(values, start=1):
            cell = ws.cell(row=r_idx, column=c_idx, value=value)
            if isinstance(value, str):
                # Kullanıcı metni asla formül olarak yorumlanmasın (CSV'deki ' öneki yerine)
                cell.data_type = "s"
            if first_session_col <= c_idx < first_session_col + len(matrix.columns):
                cell.alignment = Alignment(horizontal="center")
                if value == PRESENT:
                    cell.fill = _PRESENT_FILL
                elif value == ABSENT:
                    cell.fill = _ABSENT_FILL

    widths = [14, 26, 8, *[12] * len(matrix.columns), 8, 9, 14]
    for i, width in enumerate(widths, start=1):
        ws.column_dimensions[get_column_letter(i)].width = width
    ws.row_dimensions[1].height = 30
    # Başlık satırı + öğrenci sütunları sabit kalır
    ws.freeze_panes = f"{get_column_letter(first_session_col)}2"

    out = io.BytesIO()
    wb.save(out)
    return out.getvalue()

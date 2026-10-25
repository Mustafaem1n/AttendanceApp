import re
from datetime import date, datetime, time
from typing import Annotated, Self

from pydantic import (
    BaseModel,
    BeforeValidator,
    Field,
    StringConstraints,
    model_validator,
)

from app.schemas.absence import AbsenceSummary
from app.schemas.common import StudentBrief, UserBrief


def _normalize_code(value: object) -> object:
    """ "mat 101" → "MAT101"."""
    return re.sub(r"\s+", "", value).upper() if isinstance(value, str) else value


def _blank_to_none(value: object) -> object:
    if isinstance(value, str):
        value = value.strip()
        return value or None
    return value


CourseCode = Annotated[
    str,
    BeforeValidator(_normalize_code),
    StringConstraints(min_length=2, max_length=16, pattern=r"^[A-Z0-9-]+$"),
]
CourseName = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=150)]
SectionName = Annotated[
    Annotated[str, StringConstraints(max_length=20)] | None, BeforeValidator(_blank_to_none)
]
Classroom = Annotated[
    Annotated[str, StringConstraints(max_length=50)] | None, BeforeValidator(_blank_to_none)
]
# Devamsızlık hakkı (oturum sayısı); None = sınır yok.
AbsenceLimit = Annotated[int | None, Field(ge=0, le=500)]


# --- Dönem ----------------------------------------------------------------------------


class TermCreate(BaseModel):
    name: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]
    start_date: date
    end_date: date
    is_active: bool = False

    @model_validator(mode="after")
    def _dates(self) -> Self:
        if self.start_date >= self.end_date:
            raise ValueError("start_date, end_date'ten önce olmalı")
        return self


class TermUpdate(TermCreate):
    pass


class TermOut(BaseModel):
    id: int
    name: str
    start_date: date
    end_date: date
    is_active: bool


# --- Ders / şube / program ------------------------------------------------------------


class SlotIn(BaseModel):
    weekday: Annotated[int, Field(ge=0, le=6, description="0 = Pazartesi")]
    start_time: time
    end_time: time

    @model_validator(mode="after")
    def _times(self) -> Self:
        if self.start_time >= self.end_time:
            raise ValueError("start_time, end_time'dan önce olmalı")
        return self


class SlotOut(SlotIn):
    id: int


class SectionIn(BaseModel):
    name: SectionName = None
    classroom: Classroom = None
    slots: Annotated[list[SlotIn], Field(min_length=1, max_length=14)]


class CourseCreate(BaseModel):
    code: CourseCode
    name: CourseName
    absence_limit: AbsenceLimit = None
    qr_auto_enroll: bool = True
    section: SectionIn


class CourseUpdate(BaseModel):
    code: CourseCode
    name: CourseName
    absence_limit: AbsenceLimit = None
    qr_auto_enroll: bool = True


class SectionOut(BaseModel):
    id: int
    name: str | None
    classroom: str | None
    is_archived: bool
    slots: list[SlotOut]
    student_count: int = 0


class CourseOut(BaseModel):
    id: int
    term_id: int
    code: str
    name: str
    absence_limit: int | None
    qr_auto_enroll: bool
    is_archived: bool
    sections: list[SectionOut]


class AdminCourseOut(CourseOut):
    """Super admin "Tüm dersler": dersin öğretmeniyle birlikte."""

    teacher: UserBrief


class CourseTransfer(BaseModel):
    teacher_id: int


class DeleteResult(BaseModel):
    # Yoklama/kayıt geçmişi olan şube silinmez, arşivlenir (FR-24).
    result: str = Field(pattern="^(deleted|archived)$")


class ScheduleEntry(BaseModel):
    slot_id: int
    weekday: int
    start_time: time
    end_time: time
    course_id: int
    course_code: str
    course_name: str
    section_id: int
    section_name: str | None
    classroom: str | None
    teacher_name: str


class SectionStudent(BaseModel):
    enrollment_id: int
    student: StudentBrief
    enrolled_at: datetime
    attendance: AbsenceSummary


# --- Öğrenci --------------------------------------------------------------------------


class SearchSection(BaseModel):
    id: int
    name: str | None
    classroom: str | None
    slots: list[SlotOut]
    is_enrolled: bool


class SearchResult(BaseModel):
    course_id: int
    code: str
    name: str
    teacher_name: str
    enrolled_section_id: int | None
    sections: list[SearchSection]


class EnrollmentCreate(BaseModel):
    section_id: int


class EnrollmentOut(BaseModel):
    id: int
    course_id: int
    course_code: str
    course_name: str
    teacher_name: str
    absence_limit: int | None
    section: SearchSection
    enrolled_at: datetime

"""Şu anki zamana göre öğretmenin hangi şubenin dersinde olduğunu bulur (FR-50)."""

from dataclasses import dataclass
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.models import Course, ScheduleSlot, Section, Term, User

# Ders başlangıcından bu kadar önce eşleşme başlar; ders bitişine kadar sürer.
EARLY_WINDOW = timedelta(minutes=15)


@dataclass(frozen=True, slots=True)
class SlotMatch:
    slot: ScheduleSlot
    section: Section
    course: Course


def local_now(now: datetime) -> datetime:
    return now.astimezone(ZoneInfo(get_settings().timezone))


def _in_window(slot: ScheduleSlot, local: datetime) -> bool:
    if slot.weekday != local.weekday():
        return False
    day = local.date()
    start = datetime.combine(day, slot.start_time, local.tzinfo) - EARLY_WINDOW
    end = datetime.combine(day, slot.end_time, local.tzinfo)
    return start <= local <= end


async def matching_slots(db: AsyncSession, teacher: User, now: datetime) -> list[SlotMatch]:
    local = local_now(now)
    rows = await db.execute(
        select(ScheduleSlot, Section, Course)
        .join(Section, Section.id == ScheduleSlot.section_id)
        .join(Course, Course.id == Section.course_id)
        .join(Term, Term.id == Course.term_id)
        .where(
            Course.teacher_id == teacher.id,
            Term.is_active,
            ~Course.is_archived,
            ~Section.is_archived,
            ScheduleSlot.weekday == local.weekday(),
        )
        .order_by(ScheduleSlot.start_time)
    )
    return [SlotMatch(*row) for row in rows if _in_window(row[0], local)]


async def slot_for_section(
    db: AsyncSession, teacher: User, section_id: int, now: datetime
) -> ScheduleSlot | None:
    for match in await matching_slots(db, teacher, now):
        if match.section.id == section_id:
            return match.slot
    return None

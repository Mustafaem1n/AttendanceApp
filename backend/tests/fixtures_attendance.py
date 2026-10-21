"""Yoklama testleri için ortak fixture'lar: sabitlenebilir saat ve hazır ders/öğrenciler."""

import base64
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta
from typing import Any

import pytest
from httpx import AsyncClient

from app.core.clock import utcnow
from app.main import app
from app.models import UserRole
from app.services import qr_token
from tests.conftest import Headers, LoginAs, MakeUser
from tests.test_courses import course_body, slot

# 20 Ekim 2026 Salı 09:50 (İstanbul, UTC+3)
TUESDAY_0950 = datetime(2026, 10, 20, 6, 50, tzinfo=UTC)


@dataclass
class Clock:
    now: datetime = TUESDAY_0950

    def advance(self, **kwargs: float) -> None:
        self.now += timedelta(**kwargs)

    def set_local(self, hhmm: str, day: int = 20) -> None:
        h, m = map(int, hhmm.split(":"))
        self.now = datetime(2026, 10, day, h - 3, m, tzinfo=UTC)


@pytest.fixture
def clock(client: AsyncClient) -> Clock:
    c = Clock()
    app.dependency_overrides[utcnow] = lambda: c.now
    return c


@dataclass
class World:
    client: AsyncClient
    clock: Clock
    teacher: Headers
    course: dict[str, Any]
    students: list[Headers] = field(default_factory=list)

    @property
    def section_id(self) -> int:
        return int(self.course["sections"][0]["id"])

    async def start(self, duration: int = 10, section_id: int | None = None) -> dict[str, Any]:
        r = await self.client.post(
            "/admin/sessions",
            json={"section_id": section_id or self.section_id, "duration_min": duration},
            headers=self.teacher,
        )
        assert r.status_code == 201, r.text
        return dict(r.json())

    def qr(self, session: dict[str, Any], at: datetime | None = None) -> str:
        secret = base64.urlsafe_b64decode(session["session_secret"])
        return qr_token.build(secret, session["id"], (at or self.clock.now).timestamp())

    async def scan(self, student: Headers, payload: str) -> Any:
        return await self.client.post(
            "/attendance/scan", json={"qr_payload": payload}, headers=student
        )


@pytest.fixture
async def world(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any, clock: Clock
) -> World:
    """MAT101 Şube 1: Salı 09:40-12:30, Şube 2: Çarşamba. Şube 1'de 3 öğrenci."""
    teacher = await login_as(await make_user(UserRole.ADMIN))
    await client.post("/admin/courses", json=course_body(), headers=teacher)
    course = (
        await client.post(
            "/admin/courses",
            json=course_body(section="2", slots=[slot(2, "13:40", "16:30")]),
            headers=teacher,
        )
    ).json()
    w = World(client, clock, teacher, course)
    for _ in range(3):
        student = await login_as(await make_user())
        r = await client.post("/enrollments", json={"section_id": w.section_id}, headers=student)
        assert r.status_code == 201
        w.students.append(student)
    return w

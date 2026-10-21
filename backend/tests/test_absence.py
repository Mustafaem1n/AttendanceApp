from typing import Any

import pytest
from sqlalchemy import select

from app.models import AttendanceAudit, UserRole
from app.services.absence import level_for, summarize
from tests.conftest import LoginAs, MakeUser
from tests.fixtures_attendance import World
from tests.test_courses import code

# --- Saf hesaplar --------------------------------------------------------------------


@pytest.mark.parametrize(
    ("absent", "limit", "level"),
    [
        (0, 4, "green"),
        (1, 4, "green"),
        (2, 4, "yellow"),
        (3, 4, "yellow"),
        (4, 4, "red"),
        (5, 4, "red"),
        (0, 0, "green"),
        (1, 0, "red"),
        (0, 1, "green"),
        (1, 1, "red"),
    ],
)
def test_level(absent: int, limit: int, level: str) -> None:
    assert level_for(absent, limit) == level


def test_summarize() -> None:
    s = summarize(4, present=5, absent=3)
    assert (s.held_sessions, s.remaining, s.level) == (8, 1, "yellow")
    # Sınır yoksa devamsızlık sayılır ama kalan hak / renk yoktur
    s = summarize(None, present=5, absent=3)
    assert (s.held_sessions, s.absent, s.remaining, s.level) == (8, 3, None, None)
    assert summarize(2, present=0, absent=3).remaining == -1  # sınır aşıldı


# --- Senaryo -------------------------------------------------------------------------


async def _run_sessions(world: World, attendance: list[list[int]]) -> list[dict[str, Any]]:
    """Her oturumda listedeki öğrenciler okutur, sonra oturum kapanır."""
    sessions = []
    for scanners in attendance:
        s = await world.start()
        for i in scanners:
            assert (await world.scan(world.students[i], world.qr(s))).status_code == 200
        await world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
        sessions.append(s)
        world.clock.advance(days=7)
    return sessions


async def _set_limit(world: World, limit: int | None) -> None:
    r = await world.client.put(
        f"/admin/courses/{world.course['id']}",
        json={"code": "MAT101", "name": "Matematik I", "absence_limit": limit},
        headers=world.teacher,
    )
    assert r.status_code == 200


async def _section_students(world: World) -> list[tuple[int, int, int | None, str | None]]:
    students = (
        await world.client.get(
            f"/admin/sections/{world.section_id}/students", headers=world.teacher
        )
    ).json()
    return sorted(
        (a["present"], a["absent"], a["remaining"], a["level"])
        for a in (s["attendance"] for s in students)
    )


async def test_counts_grow_as_sessions_open(world: World) -> None:
    """Planlanan oturum yok: öğretmen yoklama açtıkça sayılar kümülatif artar."""
    await _set_limit(world, 4)
    assert await _section_students(world) == [(0, 0, 4, "green")] * 3

    await _run_sessions(world, [[0, 1]])
    assert await _section_students(world) == [
        (0, 1, 3, "green"),
        (1, 0, 4, "green"),
        (1, 0, 4, "green"),
    ]

    # Açık oturumda okutmayan henüz "Gelmedi" sayılmaz; kapanınca sayılır
    s = await world.start()
    await world.scan(world.students[0], world.qr(s))
    assert await _section_students(world) == [
        (0, 1, 3, "green"),
        (1, 0, 4, "green"),
        (2, 0, 4, "green"),
    ]
    await world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
    world.clock.advance(days=7)
    assert await _section_students(world) == [
        (0, 2, 2, "yellow"),
        (1, 1, 3, "green"),
        (2, 0, 4, "green"),
    ]

    await _run_sessions(world, [[0], [0]])  # öğrenci 2: 4. devamsızlık → hak bitti
    assert await _section_students(world) == [
        (0, 4, 0, "red"),
        (1, 3, 1, "yellow"),
        (4, 0, 4, "green"),
    ]
    await _run_sessions(world, [[0]])
    assert (await _section_students(world))[0] == (0, 5, -1, "red")  # sınır aşıldı


async def test_without_limit_counts_only(world: World) -> None:
    """Ders oluşturulurken hak girilmediyse devamsızlık sayılır, kalan hak/renk yoktur."""
    assert world.course["absence_limit"] is None
    await _run_sessions(world, [[0], []])
    assert await _section_students(world) == [
        (0, 2, None, None),
        (0, 2, None, None),
        (1, 1, None, None),
    ]
    [mine] = (await world.client.get("/me/attendance", headers=world.students[1])).json()
    assert mine["absence_limit"] is None
    assert mine["summary"] == {
        "held_sessions": 2,
        "present": 0,
        "absent": 2,
        "absence_limit": None,
        "remaining": None,
        "level": None,
    }

    # Hak sonradan girilirse mevcut devamsızlıklar ondan düşer
    await _set_limit(world, 3)
    [mine] = (await world.client.get("/me/attendance", headers=world.students[1])).json()
    assert (mine["summary"]["remaining"], mine["summary"]["level"]) == (1, "yellow")


async def test_my_course_attendance(world: World) -> None:
    await _set_limit(world, 4)
    await _run_sessions(world, [[0, 1], [0], [0]])

    [mine] = (await world.client.get("/me/attendance", headers=world.students[1])).json()
    assert (mine["course_code"], mine["section_name"], mine["absence_limit"]) == ("MAT101", "1", 4)
    assert mine["summary"] == {
        "held_sessions": 3,
        "present": 1,
        "absent": 2,
        "absence_limit": 4,
        "remaining": 2,
        "level": "yellow",
    }
    detail = (
        await world.client.get(f"/me/attendance/{mine['course_id']}", headers=world.students[1])
    ).json()
    assert [(s["status"], s["source"]) for s in detail["sessions"]] == [
        ("absent", "auto"),
        ("absent", "auto"),
        ("present", "qr"),
    ]  # en yenisi önce


async def test_manual_edit_with_audit(world: World, sessionmaker: Any) -> None:
    await _set_limit(world, 4)
    [s] = await _run_sessions(world, [[0]])
    roster = (
        await world.client.get(f"/admin/sessions/{s['id']}/records", headers=world.teacher)
    ).json()
    assert sorted((r["status"], r["source"]) for r in roster) == [
        ("absent", "auto"),
        ("absent", "auto"),
        ("present", "qr"),
    ]
    absent = next(r for r in roster if r["status"] == "absent")

    r = await world.client.patch(
        f"/admin/records/{absent['record_id']}",
        json={"status": "present"},
        headers=world.teacher,
    )
    assert r.status_code == 200
    edited = r.json()
    assert (edited["status"], edited["source"]) == ("present", "manual")
    assert edited["edited_at"] and edited["edited_by_name"]
    # Düzeltme devamsızlık hakkına yansır
    assert await _section_students(world) == [
        (0, 1, 3, "green"),
        (1, 0, 4, "green"),
        (1, 0, 4, "green"),
    ]

    # Aynı duruma "değiştirmek" audit yazmaz; geri almak yazar
    for status in ("present", "absent"):
        await world.client.patch(
            f"/admin/records/{absent['record_id']}",
            json={"status": status},
            headers=world.teacher,
        )
    async with sessionmaker() as db:
        audit = (
            await db.execute(
                select(AttendanceAudit.old_status, AttendanceAudit.new_status).order_by(
                    AttendanceAudit.id
                )
            )
        ).all()
    assert [tuple(a) for a in audit] == [("absent", "present"), ("present", "absent")]

    d = (await world.client.get(f"/admin/sessions/{s['id']}", headers=world.teacher)).json()
    assert (d["present_count"], d["total_count"]) == (1, 3)

    r = await world.client.patch(
        f"/admin/records/{absent['record_id']}",
        json={"status": "izinli"},
        headers=world.teacher,
    )
    assert code(r) == "VALIDATION_ERROR"


async def test_edit_permissions(world: World, make_user: MakeUser, login_as: LoginAs) -> None:
    [s] = await _run_sessions(world, [[]])
    roster = (
        await world.client.get(f"/admin/sessions/{s['id']}/records", headers=world.teacher)
    ).json()
    record_id = roster[0]["record_id"]
    other = await login_as(await make_user(UserRole.ADMIN))
    for headers, expected in [(other, 404), (world.students[0], 403)]:
        r = await world.client.patch(
            f"/admin/records/{record_id}", json={"status": "present"}, headers=headers
        )
        assert r.status_code == expected
    r = await world.client.get(f"/admin/sessions/{s['id']}/records", headers=other)
    assert r.status_code == 404
    r = await world.client.get(f"/admin/sections/{world.section_id}/students", headers=other)
    assert r.status_code == 404


async def test_open_session_roster_includes_pending(world: World) -> None:
    s = await world.start()
    await world.scan(world.students[0], world.qr(s))
    roster = (
        await world.client.get(f"/admin/sessions/{s['id']}/records", headers=world.teacher)
    ).json()
    assert sorted((r["status"] or "-", r["record_id"] is None) for r in roster) == [
        ("-", True),
        ("-", True),
        ("present", False),
    ]


async def test_section_switch_keeps_absences(world: World) -> None:
    """Öğrenci şube değiştirse de dersteki devamsızlıkları kendisiyle gelir."""
    await _run_sessions(world, [[], []])
    student = world.students[2]
    [mine] = (await world.client.get("/me/attendance", headers=student)).json()
    await world.client.delete(f"/enrollments/{mine['enrollment_id']}", headers=student)
    other_section = world.course["sections"][1]["id"]
    await world.client.post("/enrollments", json={"section_id": other_section}, headers=student)

    [mine] = (await world.client.get("/me/attendance", headers=student)).json()
    assert mine["section_name"] == "2"
    assert mine["summary"]["absent"] == 2
    detail = (await world.client.get(f"/me/attendance/{mine['course_id']}", headers=student)).json()
    assert len(detail["sessions"]) == 2


async def test_my_attendance_other_course(world: World) -> None:
    r = await world.client.get("/me/attendance/99999", headers=world.students[0])
    assert r.status_code == 404
    r = await world.client.get("/me/attendance", headers=world.teacher)
    assert r.status_code == 403

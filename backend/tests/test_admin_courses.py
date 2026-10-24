"""Super admin "Tüm dersler" + ders devri; öğrenci detay sayfası."""

from typing import Any

from httpx import AsyncClient

from app.models import UserRole
from tests.conftest import LoginAs, MakeUser
from tests.fixtures_attendance import World
from tests.test_courses import code, course_body, slot


async def _me(c: AsyncClient, headers: dict[str, str]) -> Any:
    return (await c.get("/auth/me", headers=headers)).json()


async def test_all_courses_and_transfer(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    c = world.client
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN))
    other_user = await make_user(UserRole.ADMIN, first_name="Yeni", last_name="Hoca")
    other = await login_as(other_user)
    await c.post(
        "/admin/courses",
        json=course_body("FIZ101", name="Fizik I", slots=[slot(3, "09:00", "10:00")]),
        headers=other,
    )
    s = await world.start()
    await world.scan(world.students[0], world.qr(s))
    await c.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)

    courses = (await c.get("/super/courses", headers=sa)).json()
    assert [(x["code"], x["teacher"]["last_name"]) for x in courses] == [
        ("FIZ101", "Hoca"),
        ("MAT101", courses[1]["teacher"]["last_name"]),
    ]
    assert courses[1]["sections"][0]["student_count"] == 3
    only = await c.get("/super/courses", params={"teacher_id": other_user.id}, headers=sa)
    assert [x["code"] for x in only.json()] == ["FIZ101"]
    found = await c.get("/super/courses", params={"q": "matem"}, headers=sa)
    assert [x["code"] for x in found.json()] == ["MAT101"]
    assert (await c.get("/super/courses", headers=world.teacher)).status_code == 403

    mat_id = world.course["id"]
    # Yeni öğretmenin programıyla çakışma (Salı 09:40-12:30)
    await c.post(
        "/admin/courses",
        json=course_body("KIM101", name="Kimya", slots=[slot(1, "10:00", "11:00")]),
        headers=other,
    )
    r = await c.post(
        f"/super/courses/{mat_id}/transfer", json={"teacher_id": other_user.id}, headers=sa
    )
    assert code(r) == "SCHEDULE_CONFLICT"
    kim = next(
        x for x in (await c.get("/admin/courses", headers=other)).json() if x["code"] == "KIM101"
    )
    await c.delete(f"/admin/courses/{kim['id']}", headers=other)

    # Öğrenci veya kapalı hesap hedef olamaz
    student = await _me(c, world.students[0])
    r = await c.post(
        f"/super/courses/{mat_id}/transfer", json={"teacher_id": student["id"]}, headers=sa
    )
    assert code(r) == "TEACHER_NOT_FOUND"

    r = await c.post(
        f"/super/courses/{mat_id}/transfer", json={"teacher_id": other_user.id}, headers=sa
    )
    assert r.status_code == 200, r.text
    assert r.json()["teacher"]["id"] == other_user.id

    # Ders, öğrencileri ve yoklama geçmişiyle yeni öğretmende; eskisinde yok
    assert (await c.get(f"/admin/courses/{mat_id}", headers=world.teacher)).status_code == 404
    moved = (await c.get(f"/admin/courses/{mat_id}", headers=other)).json()
    assert moved["sections"][0]["student_count"] == 3
    sessions = (await c.get(f"/admin/sections/{world.section_id}/sessions", headers=other)).json()
    assert [x["id"] for x in sessions] == [s["id"]]

    # Aynı kodla dersi olan öğretmene devredilemez
    await c.post(
        "/admin/courses",
        json=course_body("MAT101", slots=[slot(4, "09:00", "10:00")]),
        headers=world.teacher,
    )
    old_teacher = await _me(c, world.teacher)
    r = await c.post(
        f"/super/courses/{mat_id}/transfer", json={"teacher_id": old_teacher["id"]}, headers=sa
    )
    assert code(r) == "COURSE_CODE_TAKEN"


async def test_student_detail(world: World, make_user: MakeUser, login_as: LoginAs) -> None:
    c = world.client
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN))
    other = await login_as(await make_user(UserRole.ADMIN))
    await c.post(
        "/admin/courses",
        json=course_body("FIZ101", name="Fizik I", slots=[slot(3, "09:00", "10:00")]),
        headers=other,
    )
    fiz = (await c.get("/admin/courses", headers=other)).json()[0]
    student_h = world.students[0]
    await c.post("/enrollments", json={"section_id": fiz["sections"][0]["id"]}, headers=student_h)
    student = await _me(c, student_h)
    s = await world.start()
    await world.scan(student_h, world.qr(s))
    await c.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)

    # Öğretmen yalnızca kendi dersini görür
    d = (await c.get(f"/admin/students/{student['id']}", headers=world.teacher)).json()
    assert d["student"]["id"] == student["id"]
    assert d["is_active"] is True
    assert [x["course_code"] for x in d["courses"]] == ["MAT101"]
    assert [(x["session_id"], x["status"]) for x in d["courses"][0]["sessions"]] == [
        (s["id"], "present")
    ]
    assert [x["platform"] for x in d["devices"]] == ["android"]

    # Super admin hepsini
    d = (await c.get(f"/admin/students/{student['id']}", headers=sa)).json()
    assert sorted(x["course_code"] for x in d["courses"]) == ["FIZ101", "MAT101"]

    # Dersine kayıtlı olmayan öğrenci: 404; öğrenci erişemez
    outsider = await make_user()
    r = await c.get(f"/admin/students/{outsider.id}", headers=world.teacher)
    assert r.status_code == 404
    assert (await c.get(f"/admin/students/{student['id']}", headers=student_h)).status_code == 403

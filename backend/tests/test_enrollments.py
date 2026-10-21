import asyncio
from typing import Any

from httpx import AsyncClient

from app.models import UserRole
from tests.conftest import Headers, LoginAs, MakeUser
from tests.test_courses import code, course_body, slot


async def _setup(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs
) -> tuple[Headers, Headers, dict[str, Any]]:
    """MAT101 (Şube 1: Salı, Şube 2: Çarşamba) + bir öğrenci."""
    teacher = await login_as(await make_user(UserRole.ADMIN, first_name="Ayşe", last_name="Hoca"))
    await client.post("/admin/courses", json=course_body(), headers=teacher)
    course = (
        await client.post(
            "/admin/courses",
            json=course_body(section="2", slots=[slot(2, "13:40", "16:30")]),
            headers=teacher,
        )
    ).json()
    student = await login_as(await make_user())
    return teacher, student, course


async def test_search(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    teacher, student, _ = await _setup(client, make_user, login_as)
    await client.post(
        "/admin/courses",
        json=course_body(code="MAT201", name="Matematik II", slots=[slot(4, "09:00", "10:00")]),
        headers=teacher,
    )
    await client.post(
        "/admin/courses",
        json=course_body(code="FIZ101", slots=[slot(4, "11:00", "12:00")]),
        headers=teacher,
    )

    results = (await client.get("/courses/search?code=mat101", headers=student)).json()
    [mat] = results
    assert (mat["code"], mat["teacher_name"], mat["enrolled_section_id"]) == (
        "MAT101",
        "Ayşe Hoca",
        None,
    )
    assert [s["name"] for s in mat["sections"]] == ["1", "2"]
    assert mat["sections"][0]["classroom"] == "B-204"

    results = (await client.get("/courses/search?code=MAT", headers=student)).json()
    assert [r["code"] for r in results] == ["MAT101", "MAT201"]

    assert (await client.get("/courses/search?code=X%25", headers=student)).status_code == 422
    assert (await client.get("/courses/search?code=MAT", headers=teacher)).status_code == 403


async def test_enroll_and_leave(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    teacher, student, course = await _setup(client, make_user, login_as)
    s1, s2 = (s["id"] for s in course["sections"])

    r = await client.post("/enrollments", json={"section_id": s1}, headers=student)
    assert r.status_code == 201
    enrollment = r.json()
    assert (enrollment["course_code"], enrollment["section"]["name"]) == ("MAT101", "1")

    # FR-32: aynı derste ikinci şubeye katılamaz
    r = await client.post("/enrollments", json={"section_id": s2}, headers=student)
    assert (r.status_code, code(r)) == (409, "ALREADY_ENROLLED")
    assert r.json()["error"]["details"]["section_id"] == s1

    search = (await client.get("/courses/search?code=MAT101", headers=student)).json()[0]
    assert search["enrolled_section_id"] == s1
    assert [s["is_enrolled"] for s in search["sections"]] == [True, False]

    mine = (await client.get("/me/enrollments", headers=student)).json()
    assert [e["id"] for e in mine] == [enrollment["id"]]
    schedule = (await client.get("/me/schedule", headers=student)).json()
    assert [(e["weekday"], e["course_code"], e["teacher_name"]) for e in schedule] == [
        (1, "MAT101", "Ayşe Hoca")
    ]

    # Öğretmen öğrenciyi şubede görür
    students = (await client.get(f"/admin/sections/{s1}/students", headers=teacher)).json()
    assert len(students) == 1
    courses = (await client.get("/admin/courses", headers=teacher)).json()
    assert [s["student_count"] for s in courses[0]["sections"]] == [1, 0]

    # Ayrıl → başka şubeye katılabilir (FR-33)
    assert (
        await client.delete(f"/enrollments/{enrollment['id']}", headers=student)
    ).status_code == 204
    assert (await client.get("/me/schedule", headers=student)).json() == []
    assert (
        await client.delete(f"/enrollments/{enrollment['id']}", headers=student)
    ).status_code == 404
    r = await client.post("/enrollments", json={"section_id": s2}, headers=student)
    assert r.status_code == 201


async def test_cannot_touch_others_enrollment(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    _, student, course = await _setup(client, make_user, login_as)
    e = (
        await client.post(
            "/enrollments", json={"section_id": course["sections"][0]["id"]}, headers=student
        )
    ).json()
    other = await login_as(await make_user())
    assert (await client.delete(f"/enrollments/{e['id']}", headers=other)).status_code == 404
    r = await client.post("/enrollments", json={"section_id": 99999}, headers=other)
    assert r.status_code == 404


async def test_concurrent_enroll_two_sections(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    _, student, course = await _setup(client, make_user, login_as)
    results = await asyncio.gather(
        *[
            client.post("/enrollments", json={"section_id": s["id"]}, headers=student)
            for s in course["sections"]
        ]
    )
    assert sorted(r.status_code for r in results) == [201, 409]
    assert len((await client.get("/me/enrollments", headers=student)).json()) == 1


async def test_section_with_history_is_archived(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    """FR-24: geçmişi olan şube silinmez, arşivlenir; öğrenci kaydı kapanır."""
    teacher, student, course = await _setup(client, make_user, login_as)
    s1, s2 = (s["id"] for s in course["sections"])
    await client.post("/enrollments", json={"section_id": s1}, headers=student)

    r = await client.delete(f"/admin/sections/{s1}", headers=teacher)
    assert r.json() == {"result": "archived"}
    assert (await client.get("/me/schedule", headers=student)).json() == []
    assert (await client.get("/me/enrollments", headers=student)).json() == []
    # Arşivlenen şubeye katılınamaz, aramada görünmez
    r = await client.post("/enrollments", json={"section_id": s1}, headers=student)
    assert r.status_code == 404
    search = (await client.get("/courses/search?code=MAT101", headers=student)).json()
    assert [s["id"] for s in search[0]["sections"]] == [s2]
    # Arşivlenen şubeyle aynı adda yeni şube açılabilir ve eski saat artık çakışmaz
    r = await client.post(
        f"/admin/courses/{course['id']}/sections",
        json={"name": "1", "slots": [slot(1, "09:40", "12:30")]},
        headers=teacher,
    )
    assert r.status_code == 201

    # Ders silinince geçmişi olan ders arşivlenir
    r = await client.delete(f"/admin/courses/{course['id']}", headers=teacher)
    assert r.json() == {"result": "archived"}
    assert (await client.get("/admin/courses", headers=teacher)).json() == []
    archived = (await client.get("/admin/courses?include_archived=true", headers=teacher)).json()
    assert archived[0]["is_archived"] is True
    assert (await client.get("/courses/search?code=MAT101", headers=student)).json() == []


async def test_term_change_hides_old_courses(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    teacher, student, course = await _setup(client, make_user, login_as)
    e = (
        await client.post(
            "/enrollments", json={"section_id": course["sections"][0]["id"]}, headers=student
        )
    ).json()

    sa = await login_as(await make_user(UserRole.SUPER_ADMIN))
    await client.post(
        "/admin/terms",
        json={
            "name": "2026-2027 Bahar",
            "start_date": "2027-02-08",
            "end_date": "2027-06-11",
            "is_active": True,
        },
        headers=sa,
    )

    assert (await client.get("/me/schedule", headers=student)).json() == []
    assert (await client.get("/admin/courses", headers=teacher)).json() == []
    old = (await client.get(f"/admin/courses?term_id={active_term['id']}", headers=teacher)).json()
    assert [c["code"] for c in old] == ["MAT101"]
    # Geçmiş dönemin dersinden ayrılınamaz
    r = await client.delete(f"/enrollments/{e['id']}", headers=student)
    assert (r.status_code, code(r)) == (409, "TERM_CLOSED")

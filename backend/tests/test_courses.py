from typing import Any

from httpx import AsyncClient

from app.models import UserRole
from tests.conftest import LoginAs, MakeUser


def slot(weekday: int, start: str, end: str) -> dict[str, Any]:
    return {"weekday": weekday, "start_time": start, "end_time": end}


def course_body(
    code: str = "MAT101",
    section: str | None = "1",
    slots: list[dict[str, Any]] | None = None,
    **kw: Any,
) -> dict[str, Any]:
    return {
        "code": code,
        "name": kw.get("name", "Matematik I"),
        # Devamsızlık hakkı opsiyonel; verilmezse alan hiç gönderilmez (sınır yok).
        **({"absence_limit": kw["absence_limit"]} if "absence_limit" in kw else {}),
        "section": {
            "name": section,
            "classroom": kw.get("classroom", "B-204"),
            "slots": slots or [slot(1, "09:40", "12:30")],
        },
    }


def code(r: Any) -> str:
    return str(r.json()["error"]["code"])


async def test_terms(client: AsyncClient, make_user: MakeUser, login_as: LoginAs) -> None:
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN))
    teacher = await login_as(await make_user(UserRole.ADMIN))

    r = await client.get("/terms/active", headers=teacher)
    assert r.json() is None

    body = {"name": "2025-2026 Bahar", "start_date": "2026-02-09", "end_date": "2026-06-12"}
    old = (await client.post("/admin/terms", json={**body, "is_active": True}, headers=sa)).json()
    new = (
        await client.post(
            "/admin/terms",
            json={
                "name": "2026-2027 Güz",
                "start_date": "2026-09-21",
                "end_date": "2027-01-15",
                "is_active": True,
            },
            headers=sa,
        )
    ).json()

    # Aktif dönem tek tanedir
    terms = (await client.get("/admin/terms", headers=teacher)).json()
    assert [(t["name"], t["is_active"]) for t in terms] == [
        ("2026-2027 Güz", True),
        ("2025-2026 Bahar", False),
    ]
    assert (await client.get("/terms/active", headers=teacher)).json()["id"] == new["id"]

    # Eski dönemi yeniden aktifleştir
    r = await client.put(f"/admin/terms/{old['id']}", json={**body, "is_active": True}, headers=sa)
    assert r.json()["is_active"] is True
    assert (await client.get("/terms/active", headers=teacher)).json()["id"] == old["id"]

    # Doğrulamalar ve yetki
    r = await client.post("/admin/terms", json={**body, "name": "x"}, headers=sa)
    assert r.status_code == 201  # aynı tarihlerle farklı adlı dönem olabilir
    r = await client.post(
        "/admin/terms", json={**body, "name": "Ters", "start_date": "2026-07-01"}, headers=sa
    )
    assert code(r) == "VALIDATION_ERROR"
    r = await client.post("/admin/terms", json={**body, "name": "2025-2026 Bahar"}, headers=sa)
    assert code(r) == "TERM_NAME_TAKEN"
    r = await client.post("/admin/terms", json={**body, "name": "Yeni"}, headers=teacher)
    assert code(r) == "FORBIDDEN"


async def test_no_active_term(client: AsyncClient, make_user: MakeUser, login_as: LoginAs) -> None:
    teacher = await login_as(await make_user(UserRole.ADMIN))
    r = await client.post("/admin/courses", json=course_body(), headers=teacher)
    assert (r.status_code, code(r)) == (409, "NO_ACTIVE_TERM")


async def test_create_course_groups_sections_by_code(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    """FR-22: aynı öğretmenin aynı koddaki şubeleri tek ders altında."""
    t = await login_as(await make_user(UserRole.ADMIN))

    r = await client.post("/admin/courses", json=course_body(code="mat 101"), headers=t)
    assert r.status_code == 201
    course = r.json()
    assert course["code"] == "MAT101"
    assert course["term_id"] == active_term["id"]
    assert course["sections"][0]["slots"][0]["start_time"] == "09:40:00"

    r = await client.post(
        "/admin/courses",
        json=course_body(section="2", slots=[slot(2, "13:40", "16:30")]),
        headers=t,
    )
    r = await client.post(
        "/admin/courses",
        json=course_body(section="3", slots=[slot(0, "09:40", "11:30"), slot(3, "13:40", "15:30")]),
        headers=t,
    )
    grouped = r.json()
    assert grouped["id"] == course["id"]
    assert [(s["name"], len(s["slots"])) for s in grouped["sections"]] == [
        ("1", 1),
        ("2", 1),
        ("3", 2),
    ]

    courses = (await client.get("/admin/courses", headers=t)).json()
    assert len(courses) == 1

    # Aynı şube adı iki kez olamaz
    r = await client.post(
        "/admin/courses",
        json=course_body(section="1", slots=[slot(4, "08:00", "09:00")]),
        headers=t,
    )
    assert (r.status_code, code(r)) == (409, "SECTION_NAME_TAKEN")

    # Başka öğretmen aynı kodu kendi dersi olarak açabilir
    other = await login_as(await make_user(UserRole.ADMIN))
    r = await client.post("/admin/courses", json=course_body(), headers=other)
    assert r.status_code == 201
    assert r.json()["id"] != course["id"]


async def test_schedule_conflicts(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    """FR-23: aynı öğretmenin aynı gün-saatte iki dersi olamaz."""
    t = await login_as(await make_user(UserRole.ADMIN))
    await client.post("/admin/courses", json=course_body(), headers=t)  # Salı 09:40-12:30

    r = await client.post(
        "/admin/courses",
        json=course_body(code="FIZ101", slots=[slot(1, "12:00", "13:00")]),
        headers=t,
    )
    assert (r.status_code, code(r)) == (409, "SCHEDULE_CONFLICT")
    [conflict] = r.json()["error"]["details"]["conflicts"]
    assert conflict == {
        "weekday": 1,
        "start_time": "09:40",
        "end_time": "12:30",
        "course_code": "MAT101",
        "section_name": "1",
    }

    # Uç uca eklenen ders çakışma sayılmaz
    r = await client.post(
        "/admin/courses",
        json=course_body(code="FIZ101", slots=[slot(1, "12:30", "14:00")]),
        headers=t,
    )
    assert r.status_code == 201

    # Formdaki satırlar kendi aralarında çakışamaz
    r = await client.post(
        "/admin/courses",
        json=course_body(
            code="KIM101", slots=[slot(4, "09:00", "11:00"), slot(4, "10:00", "12:00")]
        ),
        headers=t,
    )
    assert code(r) == "SCHEDULE_CONFLICT"

    # Başka öğretmenin aynı saatteki dersi çakışma değildir
    other = await login_as(await make_user(UserRole.ADMIN))
    r = await client.post("/admin/courses", json=course_body(), headers=other)
    assert r.status_code == 201

    # Şube güncellenirken kendisiyle çakışmaz, diğerleriyle çakışır
    course = (await client.get("/admin/courses", headers=t)).json()
    mat = next(c for c in course if c["code"] == "MAT101")
    sid = mat["sections"][0]["id"]
    r = await client.put(
        f"/admin/sections/{sid}",
        json={"name": "1", "classroom": "A-101", "slots": [slot(1, "09:00", "12:00")]},
        headers=t,
    )
    assert r.status_code == 200
    assert r.json()["classroom"] == "A-101"
    r = await client.put(
        f"/admin/sections/{sid}",
        json={"name": "1", "slots": [slot(1, "13:00", "14:00")]},
        headers=t,
    )  # FIZ101 ile
    assert code(r) == "SCHEDULE_CONFLICT"


async def test_validation(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    t = await login_as(await make_user(UserRole.ADMIN))
    cases = [
        course_body(code=""),
        course_body(code="MAT 101!"),
        course_body(name="  "),
        course_body(absence_limit=-1),
        course_body(absence_limit=501),
        course_body(absence_limit="dört"),
        course_body(slots=[slot(7, "09:00", "10:00")]),
        course_body(slots=[slot(1, "10:00", "09:00")]),
        {**course_body(), "section": {"name": "1", "slots": []}},
    ]
    for body in cases:
        r = await client.post("/admin/courses", json=body, headers=t)
        assert (r.status_code, code(r)) == (422, "VALIDATION_ERROR"), body

    # Boş şube adı = şubesiz ders; devamsızlık hakkı verilmezse sınır yok
    r = await client.post("/admin/courses", json=course_body(section="  ", classroom=""), headers=t)
    assert r.json()["absence_limit"] is None
    assert r.json()["sections"][0]["name"] is None
    assert r.json()["sections"][0]["classroom"] is None


async def test_update_course(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    t = await login_as(await make_user(UserRole.ADMIN))
    mat = (await client.post("/admin/courses", json=course_body(), headers=t)).json()
    await client.post(
        "/admin/courses",
        json=course_body(code="FIZ101", slots=[slot(3, "09:00", "10:00")]),
        headers=t,
    )

    r = await client.put(
        f"/admin/courses/{mat['id']}",
        json={"code": "mat102", "name": "Matematik II", "absence_limit": 4},
        headers=t,
    )
    assert (r.json()["code"], r.json()["name"], r.json()["absence_limit"]) == (
        "MAT102",
        "Matematik II",
        4,
    )

    # Hak sonradan kaldırılabilir (sınır yok)
    r = await client.put(
        f"/admin/courses/{mat['id']}",
        json={"code": "MAT102", "name": "Matematik II", "absence_limit": None},
        headers=t,
    )
    assert r.json()["absence_limit"] is None

    r = await client.put(
        f"/admin/courses/{mat['id']}",
        json={"code": "FIZ101", "name": "x"},
        headers=t,
    )
    assert (r.status_code, code(r)) == (409, "COURSE_CODE_TAKEN")


async def test_teacher_isolation(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    """NFR-07: öğretmen başka öğretmenin dersini göremez/değiştiremez."""
    owner = await login_as(await make_user(UserRole.ADMIN))
    course = (await client.post("/admin/courses", json=course_body(), headers=owner)).json()
    sid = course["sections"][0]["id"]

    other = await login_as(await make_user(UserRole.ADMIN))
    assert (await client.get("/admin/courses", headers=other)).json() == []
    for method, url, body in [
        ("GET", f"/admin/courses/{course['id']}", None),
        (
            "PUT",
            f"/admin/courses/{course['id']}",
            {"code": "X1", "name": "x"},
        ),
        ("DELETE", f"/admin/courses/{course['id']}", None),
        ("POST", f"/admin/courses/{course['id']}/sections", {"slots": [slot(5, "09:00", "10:00")]}),
        ("PUT", f"/admin/sections/{sid}", {"slots": [slot(5, "09:00", "10:00")]}),
        ("DELETE", f"/admin/sections/{sid}", None),
        ("GET", f"/admin/sections/{sid}/students", None),
    ]:
        r = await client.request(method, url, json=body, headers=other)
        assert r.status_code == 404, (method, url)

    student = await login_as(await make_user())
    r = await client.get("/admin/courses", headers=student)
    assert r.status_code == 403


async def test_delete_without_history_deletes(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    t = await login_as(await make_user(UserRole.ADMIN))
    course = (await client.post("/admin/courses", json=course_body(), headers=t)).json()
    r = await client.post(
        f"/admin/courses/{course['id']}/sections",
        json={"name": "2", "slots": [slot(2, "09:00", "10:00")]},
        headers=t,
    )
    s2 = r.json()["sections"][1]["id"]

    r = await client.delete(f"/admin/sections/{s2}", headers=t)
    assert r.json() == {"result": "deleted"}
    r = await client.delete(f"/admin/courses/{course['id']}", headers=t)
    assert r.json() == {"result": "deleted"}
    assert (await client.get(f"/admin/courses/{course['id']}", headers=t)).status_code == 404


async def test_teacher_schedule(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    t = await login_as(await make_user(UserRole.ADMIN))
    await client.post(
        "/admin/courses",
        json=course_body(slots=[slot(3, "13:40", "15:30"), slot(0, "09:40", "11:30")]),
        headers=t,
    )
    await client.post(
        "/admin/courses",
        json=course_body(
            code="FIZ101", name="Fizik", section=None, slots=[slot(0, "13:00", "14:00")]
        ),
        headers=t,
    )

    entries = (await client.get("/admin/schedule", headers=t)).json()
    assert [
        (e["weekday"], e["start_time"][:5], e["course_code"], e["section_name"]) for e in entries
    ] == [(0, "09:40", "MAT101", "1"), (0, "13:00", "FIZ101", None), (3, "13:40", "MAT101", "1")]

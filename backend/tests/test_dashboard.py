"""Web paneli uçları: süre uzatma, elle "Geldi", pano, sistem özeti, ekrandaki devam matrisi."""

from typing import Any

from httpx import AsyncClient

from app.models import UserRole
from tests.conftest import LoginAs, MakeUser
from tests.fixtures_attendance import World
from tests.test_courses import code, course_body


async def _me(c: AsyncClient, headers: dict[str, str]) -> Any:
    return (await c.get("/auth/me", headers=headers)).json()


async def test_extend_session(world: World) -> None:
    c = world.client
    s = await world.start(duration=10)
    r = await c.post(
        f"/admin/sessions/{s['id']}/extend", json={"minutes": 5}, headers=world.teacher
    )
    assert r.status_code == 200, r.text
    assert r.json()["ends_at"] > s["ends_at"]

    # Toplam en fazla 4 saat
    for _ in range(3):
        await c.post(
            f"/admin/sessions/{s['id']}/extend", json={"minutes": 60}, headers=world.teacher
        )
    r = await c.post(
        f"/admin/sessions/{s['id']}/extend", json={"minutes": 60}, headers=world.teacher
    )
    assert code(r) == "SESSION_TOO_LONG"
    r = await c.post(
        f"/admin/sessions/{s['id']}/extend", json={"minutes": 0}, headers=world.teacher
    )
    assert r.status_code == 422

    # Uzatılan süre gerçekten geçerli: eski bitişten sonra da okutulabilir
    world.clock.advance(minutes=12)
    r = await world.scan(world.students[0], world.qr(s))
    assert r.status_code == 200, r.text

    # Kapanmış oturum uzatılamaz
    await c.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
    r = await c.post(
        f"/admin/sessions/{s['id']}/extend", json={"minutes": 5}, headers=world.teacher
    )
    assert code(r) == "SESSION_CLOSED"


async def test_mark_present_during_session(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    c = world.client
    s = await world.start()
    student = await _me(c, world.students[1])

    r = await c.post(
        f"/admin/sessions/{s['id']}/mark-present",
        json={"student_id": student["id"]},
        headers=world.teacher,
    )
    assert r.status_code == 200, r.text
    assert r.json()["student_id"] == student["id"]

    # Tekrar işaretlenemez, öğrenci de artık okutamaz
    r = await c.post(
        f"/admin/sessions/{s['id']}/mark-present",
        json={"student_id": student["id"]},
        headers=world.teacher,
    )
    assert code(r) == "ALREADY_MARKED"
    assert code(await world.scan(world.students[1], world.qr(s))) == "ALREADY_MARKED"

    # Şubede olmayan öğrenci işaretlenemez; başka öğretmen işaretleyemez
    outsider = await make_user()
    r = await c.post(
        f"/admin/sessions/{s['id']}/mark-present",
        json={"student_id": outsider.id},
        headers=world.teacher,
    )
    assert code(r) == "NOT_ENROLLED"
    other = await login_as(await make_user(UserRole.ADMIN))
    r = await c.post(
        f"/admin/sessions/{s['id']}/mark-present", json={"student_id": student["id"]}, headers=other
    )
    assert r.status_code == 404

    detail = (await c.get(f"/admin/sessions/{s['id']}", headers=world.teacher)).json()
    assert detail["present_count"] == 1
    records = (await c.get(f"/admin/sessions/{s['id']}/records", headers=world.teacher)).json()
    marked = next(r for r in records if r["student"]["id"] == student["id"])
    assert (marked["status"], marked["source"]) == ("present", "manual")


async def test_teacher_dashboard(world: World) -> None:
    c = world.client
    # Hak 1 olan ikinci ders: bir öğrenci 1 kez gelmez → hakkı biter (kırmızı)
    await c.post(
        "/admin/courses",
        json=course_body(
            "FIZ101",
            slots=[{"weekday": 1, "start_time": "13:00", "end_time": "14:00"}],
            absence_limit=1,
        ),
        headers=world.teacher,
    )
    courses = (await c.get("/admin/courses", headers=world.teacher)).json()
    fiz = next(x for x in courses if x["code"] == "FIZ101")
    fiz_section = fiz["sections"][0]["id"]
    for st in world.students[:2]:
        await c.post("/enrollments", json={"section_id": fiz_section}, headers=st)

    s = await world.start(section_id=fiz_section)
    await world.scan(world.students[0], world.qr(s))
    await c.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
    open_one = await world.start()  # MAT101 açık

    d = (await c.get("/admin/dashboard", headers=world.teacher)).json()
    assert [x["id"] for x in d["open_sessions"]] == [open_one["id"]]
    assert [
        (x["course_code"], x["present_count"], x["total_count"]) for x in d["recent_sessions"]
    ] == [("FIZ101", 1, 2)]
    absent = await _me(c, world.students[1])
    assert [
        (x["student"]["id"], x["course_code"], x["summary"]["remaining"]) for x in d["at_risk"]
    ] == [(absent["id"], "FIZ101", 0)]

    # Öğrenci erişemez; başka öğretmenin panosu boş
    assert (await c.get("/admin/dashboard", headers=world.students[0])).status_code == 403


async def test_system_stats(world: World, make_user: MakeUser, login_as: LoginAs) -> None:
    c = world.client
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN))
    await world.start()
    disabled = await make_user()
    await c.put(f"/super/users/{disabled.id}/active", json={"is_active": False}, headers=sa)

    stats = (await c.get("/super/stats", headers=sa)).json()
    assert stats["active_term"]["name"] == "2026-2027 Güz"
    assert (stats["teachers"], stats["students"], stats["disabled_accounts"]) == (1, 3, 1)
    assert (stats["courses"], stats["sessions_today"], stats["open_sessions"]) == (1, 1, 1)
    assert stats["pending_requests"] == 0
    assert (await c.get("/super/stats", headers=world.teacher)).status_code == 403


async def test_attendance_matrix(world: World) -> None:
    c = world.client
    s1 = await world.start()
    await world.scan(world.students[0], world.qr(s1))
    await c.post(f"/admin/sessions/{s1['id']}/close", headers=world.teacher)
    world.clock.advance(days=7)
    s2 = await world.start()
    await world.scan(world.students[1], world.qr(s2))
    await c.post(f"/admin/sessions/{s2['id']}/close", headers=world.teacher)

    r = await c.get(
        "/admin/attendance-matrix", params={"course_id": world.course["id"]}, headers=world.teacher
    )
    assert r.status_code == 200, r.text
    m = r.json()
    assert [col["session_id"] for col in m["columns"]] == [s1["id"], s2["id"]]
    assert [col["label"] for col in m["columns"]] == ["20.10.2026", "27.10.2026"]
    first = await _me(c, world.students[0])
    row = next(x for x in m["rows"] if x["student_id"] == first["id"])
    assert [cell["status"] for cell in row["cells"]] == ["present", "absent"]
    assert (row["summary"]["present"], row["summary"]["absent"]) == (1, 1)

    # Hücredeki kayıt kimliğiyle düzeltme yapılır, matris güncellenir
    r = await c.patch(
        f"/admin/records/{row['cells'][1]['record_id']}",
        json={"status": "present"},
        headers=world.teacher,
    )
    assert r.status_code == 200
    m = (
        await c.get(
            "/admin/attendance-matrix",
            params={"course_id": world.course["id"], "section_id": world.section_id},
            headers=world.teacher,
        )
    ).json()
    row = next(x for x in m["rows"] if x["student_id"] == first["id"])
    assert [cell["status"] for cell in row["cells"]] == ["present", "present"]


async def test_user_search_pagination(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs
) -> None:
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN, first_name="Zeynep", last_name="Zz"))
    for n in range(5):
        await make_user(first_name="Öğr", last_name=f"Sayfa{n}")

    async def page(offset: int, limit: int) -> list[str]:
        r = await client.get(
            "/super/users",
            params={"role": "student", "offset": offset, "limit": limit},
            headers=sa,
        )
        return [u["last_name"] for u in r.json()]

    assert await page(0, 2) == ["Sayfa0", "Sayfa1"]
    assert await page(2, 2) == ["Sayfa2", "Sayfa3"]
    assert await page(4, 2) == ["Sayfa4"]
    r = await client.get("/super/users", params={"limit": 101}, headers=sa)
    assert r.status_code == 422

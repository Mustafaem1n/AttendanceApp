import asyncio
from collections import Counter
from datetime import UTC, datetime, timedelta
from typing import Any

import pytest
from httpx import AsyncClient
from sqlalchemy import func, select

from app.core.config import get_settings
from app.models import ScanAttempt, UserRole
from app.services import attendance, qr_token
from tests.conftest import PASSWORD, LoginAs, MakeUser
from tests.fixtures_attendance import World
from tests.test_courses import code, course_body, slot

# --- Şube önerisi (FR-50) ------------------------------------------------------------


@pytest.mark.parametrize(
    ("local", "matches"),
    [("09:24", 0), ("09:25", 1), ("11:00", 1), ("12:30", 1), ("12:31", 0)],
)
async def test_suggest_window(world: World, local: str, matches: int) -> None:
    world.clock.set_local(local)
    r = await world.client.get("/admin/sessions/suggest", headers=world.teacher)
    assert len(r.json()["matches"]) == matches
    if matches:
        m = r.json()["matches"][0]
        assert (m["course_code"], m["section_name"], m["start_time"]) == ("MAT101", "1", "09:40:00")


async def test_suggest_other_day_and_multiple(world: World) -> None:
    world.clock.set_local("09:50", day=21)  # Çarşamba sabahı → ders yok
    r = await world.client.get("/admin/sessions/suggest", headers=world.teacher)
    assert r.json()["matches"] == []

    # Salı 08:00-09:40 ikinci ders: 09:30'da biri bitiyor, diğeri 10 dk sonra başlıyor
    await world.client.post(
        "/admin/courses",
        json=course_body(code="FIZ101", slots=[slot(1, "08:00", "09:40")]),
        headers=world.teacher,
    )
    world.clock.set_local("09:30")
    r = await world.client.get("/admin/sessions/suggest", headers=world.teacher)
    assert [m["course_code"] for m in r.json()["matches"]] == ["FIZ101", "MAT101"]


# --- Başlatma -----------------------------------------------------------------------


async def test_start_session(world: World) -> None:
    s = await world.start(duration=15)
    assert s["status"] == "open"
    assert s["session_secret"]
    assert s["server_time"] == world.clock.now.isoformat().replace("+00:00", "Z")
    ends = datetime.fromisoformat(s["ends_at"])
    assert ends - world.clock.now == timedelta(minutes=15)
    assert (s["present_count"], s["total_count"]) == (0, 3)

    # Aynı şube için ikinci açık yoklama olamaz (FR-54)
    r = await world.client.post(
        "/admin/sessions",
        json={"section_id": world.section_id, "duration_min": 5},
        headers=world.teacher,
    )
    assert (r.status_code, code(r)) == (409, "SESSION_ALREADY_OPEN")
    assert r.json()["error"]["details"]["session_id"] == s["id"]

    # Öneri, açık oturumu da döner (QR ekranına geri dönmek için)
    r = await world.client.get("/admin/sessions/suggest", headers=world.teacher)
    assert [o["id"] for o in r.json()["open_sessions"]] == [s["id"]]

    # Diğer şube aynı anda başlatılabilir
    other = world.course["sections"][1]["id"]
    assert (await world.start(section_id=other))["id"] != s["id"]


async def test_start_validation_and_ownership(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    for duration in (0, 181):
        r = await world.client.post(
            "/admin/sessions",
            json={"section_id": world.section_id, "duration_min": duration},
            headers=world.teacher,
        )
        assert code(r) == "VALIDATION_ERROR"

    other = await login_as(await make_user(UserRole.ADMIN))
    r = await world.client.post(
        "/admin/sessions", json={"section_id": world.section_id, "duration_min": 5}, headers=other
    )
    assert r.status_code == 404
    s = await world.start()
    for method, url in [
        ("GET", f"/admin/sessions/{s['id']}"),
        ("POST", f"/admin/sessions/{s['id']}/close"),
    ]:
        assert (await world.client.request(method, url, headers=other)).status_code == 404
    r = await world.client.get(f"/admin/sessions/{s['id']}", headers=world.students[0])
    assert r.status_code == 403


# --- Okutma (FR-61) -----------------------------------------------------------------


async def test_scan_success_and_repeat(world: World) -> None:
    s = await world.start()
    r = await world.scan(world.students[0], world.qr(s))
    assert r.status_code == 200, r.text
    assert (r.json()["course_code"], r.json()["section_name"]) == ("MAT101", "1")

    r = await world.scan(world.students[0], world.qr(s))
    assert (r.status_code, code(r)) == (409, "ALREADY_MARKED")

    d = (await world.client.get(f"/admin/sessions/{s['id']}", headers=world.teacher)).json()
    assert (d["present_count"], d["total_count"]) == (1, 3)
    assert len(d["participants"]) == 1
    assert d["participants"][0]["scanned_at"]


async def test_scan_tolerance_boundary(world: World) -> None:
    s = await world.start()
    t0 = world.clock.now
    period = qr_token.PERIOD_SECONDS
    period_start = datetime.fromtimestamp(qr_token.period_at(t0.timestamp()) * period, UTC)
    payload = world.qr(s, at=period_start)

    world.clock.now = period_start + timedelta(seconds=period + 0.9)  # sonraki periyot + 0.9 sn
    assert (await world.scan(world.students[0], payload)).status_code == 200

    world.clock.now = period_start + timedelta(seconds=period + 1)  # sonraki periyot + 1 sn
    r = await world.scan(world.students[1], payload)
    assert (r.status_code, code(r)) == (400, "QR_EXPIRED")

    world.clock.now = period_start + timedelta(seconds=40)  # fotoğrafla paylaşılmış eski QR
    r = await world.scan(world.students[2], payload)
    assert code(r) == "QR_EXPIRED"


async def test_scan_invalid_qr(world: World) -> None:
    s = await world.start()
    good = world.qr(s)
    tampered = good[:-2] + ("AA" if not good.endswith("AA") else "BB")
    for payload in ["merhaba", tampered, good.replace(f"|{s['id']}|", "|99999|")]:
        r = await world.scan(world.students[0], payload)
        assert (r.status_code, code(r)) == (400, "QR_INVALID"), payload


async def test_scan_closed_session(world: World) -> None:
    s = await world.start(duration=5)
    # Süre doldu ama arka plan görevi henüz kapatmadı
    world.clock.advance(minutes=5)
    r = await world.scan(world.students[0], world.qr(s))
    assert (r.status_code, code(r)) == (409, "SESSION_CLOSED")

    s2 = await world.start(duration=5)  # süresi geçmiş oturum otomatik kapanıp yenisi açılır
    await world.client.post(f"/admin/sessions/{s2['id']}/close", headers=world.teacher)
    r = await world.scan(world.students[0], world.qr(s2))
    assert code(r) == "SESSION_CLOSED"


async def test_scan_other_section_rejected(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    s = await world.start()
    other_section = await login_as(await make_user())
    await world.client.post(
        "/enrollments",
        json={"section_id": world.course["sections"][1]["id"]},
        headers=other_section,
    )
    r = await world.scan(other_section, world.qr(s))
    assert (r.status_code, code(r)) == (409, "OTHER_SECTION")
    r = await world.client.get("/me/enrollments", headers=other_section)
    assert [e["section"]["id"] for e in r.json()] == [world.course["sections"][1]["id"]]


async def _close_session(world: World, duration: int = 10) -> None:
    s = await world.start(duration=duration)
    await world.scan(world.students[0], world.qr(s))
    r = await world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
    assert r.status_code == 200
    world.clock.advance(days=7)


async def test_scan_auto_enrolls_and_backfills(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    # İki hafta yoklama alındı; öğrenci üçüncü hafta ilk kez QR okutuyor
    await world.client.put(
        f"/admin/courses/{world.course['id']}",
        json={"code": "MAT101", "name": "Matematik I", "absence_limit": 2},
        headers=world.teacher,
    )
    await _close_session(world)
    await _close_session(world)
    s = await world.start()
    newcomer = await login_as(await make_user())

    r = await world.scan(newcomer, world.qr(s))
    assert r.status_code == 200, r.text
    assert (r.json()["enrolled"], r.json()["backfilled_absences"]) == (True, 2)

    r = await world.client.get("/me/enrollments", headers=newcomer)
    assert [e["section"]["id"] for e in r.json()] == [world.section_id]
    r = await world.client.get(f"/me/attendance/{world.course['id']}", headers=newcomer)
    summary = r.json()["summary"]
    assert (summary["present"], summary["absent"], summary["remaining"]) == (1, 2, 0)

    # Artık kayıtlı: tekrar okutma normal akışa düşer
    assert code(await world.scan(newcomer, world.qr(s))) == "ALREADY_MARKED"
    # Kayıtlı öğrenci yalnızca yoklamaya eklenir
    r = await world.scan(world.students[1], world.qr(s))
    assert (r.json()["enrolled"], r.json()["backfilled_absences"]) == (False, 0)
    detail = await world.client.get(f"/admin/sessions/{s['id']}", headers=world.teacher)
    assert (detail.json()["present_count"], detail.json()["total_count"]) == (2, 4)


async def test_scan_auto_enroll_disabled(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    s = await world.start()
    r = await world.client.put(
        f"/admin/courses/{world.course['id']}",
        json={"code": "MAT101", "name": "Matematik I", "qr_auto_enroll": False},
        headers=world.teacher,
    )
    assert r.json()["qr_auto_enroll"] is False
    stranger = await login_as(await make_user())
    r = await world.scan(stranger, world.qr(s))
    assert (r.status_code, code(r)) == (403, "NOT_ENROLLED")
    r = await world.client.get("/me/enrollments", headers=stranger)
    assert r.json() == []


async def test_scan_wrong_device_and_role(world: World) -> None:
    s = await world.start()
    wrong_device = {**world.students[0], "X-Install-Id": "baska-telefon-1"}
    r = await world.scan(wrong_device, world.qr(s))
    assert (r.status_code, code(r)) == (403, "DEVICE_MISMATCH")
    r = await world.scan(world.teacher, world.qr(s))
    assert (r.status_code, code(r)) == (403, "FORBIDDEN")
    r = await world.client.post("/attendance/scan", json={"qr_payload": world.qr(s)})
    assert r.status_code == 401


async def test_scan_attempts_are_logged(world: World, sessionmaker: Any) -> None:
    s = await world.start()
    await world.scan(world.students[0], world.qr(s))
    await world.scan(world.students[0], world.qr(s))
    await world.scan(world.students[1], "çöp")
    async with sessionmaker() as db:
        rows = (
            await db.execute(
                select(ScanAttempt.result_code, ScanAttempt.session_id).order_by(ScanAttempt.id)
            )
        ).all()
    assert [tuple(r) for r in rows] == [
        ("OK", s["id"]),
        ("ALREADY_MARKED", s["id"]),
        ("QR_INVALID", None),
    ]


# --- Kapanış ------------------------------------------------------------------------


async def test_close_marks_absent(world: World) -> None:
    s = await world.start()
    await world.scan(world.students[0], world.qr(s))
    world.clock.advance(minutes=3)

    r = await world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
    d = r.json()
    assert d["status"] == "closed"
    assert d["session_secret"] is None
    assert (d["present_count"], d["total_count"]) == (1, 3)
    assert datetime.fromisoformat(d["closed_at"]) == world.clock.now

    # Tekrar kapatmak sonucu değiştirmez
    again = (
        await world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
    ).json()
    assert (again["present_count"], again["total_count"]) == (1, 3)

    history = (
        await world.client.get(
            f"/admin/sections/{world.section_id}/sessions", headers=world.teacher
        )
    ).json()
    assert [(h["id"], h["present_count"], h["total_count"]) for h in history] == [(s["id"], 1, 3)]

    # Yoklaması olan şube silinmez, arşivlenir (FR-24)
    r = await world.client.delete(f"/admin/sections/{world.section_id}", headers=world.teacher)
    assert r.json() == {"result": "archived"}


async def test_background_close_expired(world: World, sessionmaker: Any) -> None:
    s = await world.start(duration=5)
    await world.scan(world.students[0], world.qr(s))

    world.clock.advance(minutes=4)
    assert await attendance.close_expired(sessionmaker, world.clock.now) == 0
    world.clock.advance(minutes=1, seconds=10)
    assert await attendance.close_expired(sessionmaker, world.clock.now) == 1

    d = (await world.client.get(f"/admin/sessions/{s['id']}", headers=world.teacher)).json()
    assert d["status"] == "closed"
    assert d["closed_at"] == d["ends_at"]  # geç taransa da süre bitiminde kapanmış sayılır
    assert (d["present_count"], d["total_count"]) == (1, 3)


async def test_concurrent_scans_and_close(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    """Kalabalık sınıf + okutmalar sürerken kapanış: her öğrencinin tam bir kaydı olmalı."""
    for _ in range(27):
        student = await login_as(await make_user())
        await world.client.post(
            "/enrollments", json={"section_id": world.section_id}, headers=student
        )
        world.students.append(student)
    s = await world.start()
    payload = world.qr(s)

    scans = [world.scan(st, payload) for st in world.students]
    close = world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
    *scan_results, close_result = await asyncio.gather(*scans, close)
    assert close_result.status_code == 200
    outcomes = Counter("OK" if r.status_code == 200 else code(r) for r in scan_results)
    assert set(outcomes) <= {"OK", "SESSION_CLOSED"}, outcomes

    d = (await world.client.get(f"/admin/sessions/{s['id']}", headers=world.teacher)).json()
    assert d["total_count"] == 30
    assert d["present_count"] == outcomes["OK"]


# --- Öğrenci: aktif yoklama ---------------------------------------------------------


async def test_active_session_for_student(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    student = world.students[0]
    assert (await world.client.get("/me/active-session", headers=student)).json() is None

    s = await world.start()
    a = (await world.client.get("/me/active-session", headers=student)).json()
    assert (a["session_id"], a["course_code"], a["already_marked"]) == (s["id"], "MAT101", False)

    await world.scan(student, world.qr(s))
    a = (await world.client.get("/me/active-session", headers=student)).json()
    assert a["already_marked"] is True

    stranger = await login_as(await make_user())
    assert (await world.client.get("/me/active-session", headers=stranger)).json() is None

    world.clock.advance(minutes=11)  # süre doldu
    assert (await world.client.get("/me/active-session", headers=student)).json() is None


# --- Rate limit (NFR-06) ------------------------------------------------------------


async def test_scan_rate_limit(world: World, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(get_settings(), "scan_limit_per_user", 3)
    s = await world.start()
    for _ in range(3):
        await world.scan(world.students[0], "çöp")
    r = await world.scan(world.students[0], world.qr(s))
    assert (r.status_code, code(r)) == (429, "RATE_LIMITED")
    assert r.json()["error"]["details"]["retry_after"] > 0
    # Diğer öğrenciler etkilenmez
    assert (await world.scan(world.students[1], world.qr(s))).status_code == 200


async def test_login_rate_limit(
    client: AsyncClient, make_user: MakeUser, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(get_settings(), "login_limit_per_identifier", 3)
    user = await make_user()
    body = {
        "identifier": user.email,
        "password": "yanlis-sifre",
        "install_id": "install-rl-01",
        "platform": "android",
    }
    for _ in range(3):
        assert code(await client.post("/auth/login", json=body)) == "INVALID_CREDENTIALS"
    r = await client.post("/auth/login", json=body)
    assert (r.status_code, code(r)) == (429, "RATE_LIMITED")


async def test_scan_attempt_count_matches(world: World, sessionmaker: Any) -> None:
    s = await world.start()
    await asyncio.gather(*[world.scan(st, world.qr(s)) for st in world.students])
    async with sessionmaker() as db:
        assert await db.scalar(select(func.count()).select_from(ScanAttempt)) == 3


async def test_successful_logins_do_not_count(
    client: AsyncClient, make_user: MakeUser, monkeypatch: pytest.MonkeyPatch
) -> None:
    """Aynı IP'den (kampüs ağı / proxy) çok sayıda normal giriş kilitlenmemeli."""
    monkeypatch.setattr(get_settings(), "login_limit_per_ip", 3)
    monkeypatch.setattr(get_settings(), "login_limit_per_identifier", 3)
    users = [await make_user() for _ in range(6)]
    for i, user in enumerate(users):
        body = {
            "identifier": user.email,
            "password": PASSWORD,
            "install_id": f"install-ok-{i:04d}",
            "platform": "android",
        }
        assert (await client.post("/auth/login", json=body)).status_code == 200
        assert (await client.post("/auth/login", json=body)).status_code == 200

    # Aynı IP'den 3 başarısız deneme → o IP'den girişler geçici olarak durur
    for user in users[:3]:
        r = await client.post(
            "/auth/login",
            json={
                "identifier": user.email,
                "password": "yanlis-sifre",
                "install_id": "install-x-0001",
                "platform": "android",
            },
        )
        assert code(r) == "INVALID_CREDENTIALS"
    r = await client.post(
        "/auth/login",
        json={
            "identifier": users[3].email,
            "password": PASSWORD,
            "install_id": "install-ok-0003",
            "platform": "android",
        },
    )
    assert (r.status_code, code(r)) == (429, "RATE_LIMITED")

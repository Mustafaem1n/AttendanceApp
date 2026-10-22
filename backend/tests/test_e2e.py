"""Uçtan uca senaryo (Faz 8): yalnızca HTTP API'si üzerinden, gerçek kullanıcı akışı.

super admin dönem + öğretmen açar → öğretmen ders açar → öğrenciler kayıt olup derse
katılır → yoklama başlar → QR okutulur → kapanır → devamsızlık ve export doğrulanır.
"""

import base64
import csv
import io
from typing import Any

from httpx import AsyncClient

from app.models import UserRole
from app.services import qr_token
from tests.conftest import PASSWORD, LoginAs, MakeUser
from tests.fixtures_attendance import Clock
from tests.test_courses import course_body


async def _login(client: AsyncClient, identifier: str, password: str, install_id: str) -> Any:
    r = await client.post(
        "/auth/login",
        json={
            "identifier": identifier,
            "password": password,
            "install_id": install_id,
            "platform": "android" if install_id.startswith("phone") else "web",
            "model": "Pixel 9",
        },
    )
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}", "X-Install-Id": install_id}


async def test_full_attendance_flow(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, clock: Clock
) -> None:
    # 1) Super admin: aktif dönem + öğretmen hesabı
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN))
    r = await client.post(
        "/admin/terms",
        json={
            "name": "2026-2027 Güz",
            "start_date": "2026-09-21",
            "end_date": "2027-01-15",
            "is_active": True,
        },
        headers=sa,
    )
    assert r.status_code == 201, r.text
    r = await client.post(
        "/super/teachers",
        json={
            "first_name": "Ayşe",
            "last_name": "Hoca",
            "email": "ayse@uni.edu.tr",
            "password": "hoca-sifresi-1",
        },
        headers=sa,
    )
    assert r.status_code == 201, r.text

    # 2) Öğretmen: ders açar (devamsızlık hakkı 1)
    teacher = await _login(client, "ayse@uni.edu.tr", "hoca-sifresi-1", "browser-ayse-0001")
    r = await client.post("/admin/courses", json=course_body(absence_limit=1), headers=teacher)
    assert r.status_code == 201, r.text
    course = r.json()

    # 3) Öğrenciler: kayıt → giriş (cihaz bağlanır) → ders kodu ile arama → katılım
    students = []
    for n, (first, no) in enumerate([("Can", "20260001"), ("Ece", "20260002")]):
        r = await client.post(
            "/auth/register",
            json={
                "first_name": first,
                "last_name": "Öğrenci",
                "student_no": no,
                "email": f"{first.lower()}@ogr.uni.edu.tr",
                "password": PASSWORD,
            },
        )
        assert r.status_code == 201, r.text
        h = await _login(client, no, PASSWORD, f"phone-install-{n:04d}")
        found = (await client.get("/courses/search", params={"code": "mat 101"}, headers=h)).json()
        assert [c["code"] for c in found] == ["MAT101"]
        section_id = found[0]["sections"][0]["id"]
        r = await client.post("/enrollments", json={"section_id": section_id}, headers=h)
        assert r.status_code == 201, r.text
        students.append(h)
    can, ece = students

    # 4) Öğretmen ders saatinde "Yoklama Al": şube otomatik önerilir
    suggestion = (await client.get("/admin/sessions/suggest", headers=teacher)).json()
    assert [m["section_id"] for m in suggestion["matches"]] == [section_id]
    r = await client.post(
        "/admin/sessions", json={"section_id": section_id, "duration_min": 10}, headers=teacher
    )
    assert r.status_code == 201, r.text
    session = r.json()
    assert session["total_count"] == 2

    # Öğrenci ana sayfası açık yoklamayı görür
    active = (await client.get("/me/active-session", headers=can)).json()
    assert active["session_id"] == session["id"]

    # 5) Can, öğretmen ekranındaki QR'ı okutur (QR öğretmen cihazında üretilir)
    secret = base64.urlsafe_b64decode(session["session_secret"])
    clock.advance(seconds=30)
    payload = qr_token.build(secret, session["id"], clock.now.timestamp())
    r = await client.post("/attendance/scan", json={"qr_payload": payload}, headers=can)
    assert r.status_code == 200, r.text
    assert r.json()["course_code"] == "MAT101"

    # Eski (fotoğraflanmış) QR işe yaramaz
    clock.advance(seconds=30)
    r = await client.post("/attendance/scan", json={"qr_payload": payload}, headers=ece)
    assert r.status_code == 400
    assert r.json()["error"]["code"] == "QR_EXPIRED"

    # 6) Öğretmen bitirir: Ece "Gelmedi"
    r = await client.post(f"/admin/sessions/{session['id']}/close", headers=teacher)
    assert r.status_code == 200, r.text
    closed = r.json()
    assert (closed["status"], closed["present_count"], closed["total_count"]) == ("closed", 1, 2)
    records = (await client.get(f"/admin/sessions/{session['id']}/records", headers=teacher)).json()
    assert sorted(rec["status"] for rec in records) == ["absent", "present"]

    # 7) Öğrencilerin devam durumu (hak 1 → Ece'nin hakkı bitti)
    async def summary(h: dict[str, str]) -> dict[str, Any]:
        rows = (await client.get("/me/attendance", headers=h)).json()
        return dict(rows[0]["summary"])

    assert (await summary(can))["absent"] == 0
    ece_summary = await summary(ece)
    assert (ece_summary["absent"], ece_summary["remaining"], ece_summary["level"]) == (
        1,
        0,
        "red",
    )

    # 8) Export (CSV): Can "+", Ece "-"
    r = await client.get(
        "/admin/export", params={"course_id": course["id"], "format": "csv"}, headers=teacher
    )
    assert r.status_code == 200
    header, *rows = csv.reader(io.StringIO(r.content.decode("utf-8-sig")), delimiter=";")
    assert header[:3] == ["Öğrenci No", "Ad Soyad", "Şube"]
    marks = {row[0]: row[3] for row in rows}
    assert marks == {"20260001": "+", "20260002": "-"}

    # XLSX de üretilir
    r = await client.get("/admin/export", params={"course_id": course["id"]}, headers=teacher)
    assert r.status_code == 200
    assert r.content.startswith(b"PK")  # zip (xlsx)

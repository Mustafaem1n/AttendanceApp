"""Güvenlik kontrolü (Faz 8): kimlik doğrulama, rol ve sahiplik sınırları, rate limit,
girdi doğrulaması. Uç listesi uygulamanın kendisinden alınır: yeni bir uç eklenip
korunmayı unutulursa bu testler yakalar.
"""

import re
from typing import Any

import pytest
from httpx import ASGITransport, AsyncClient
from httpx_ws import AsyncWebSocketSession, WebSocketDisconnect, aconnect_ws
from httpx_ws.transport import ASGIWebSocketTransport

from app.core.config import get_settings
from app.main import app
from app.models import UserRole
from tests.conftest import Headers, LoginAs, MakeUser
from tests.fixtures_attendance import World
from tests.test_courses import code, course_body

# Oturum açmadan çağrılabilen uçlar (cihaz talebi uçları kısa ömürlü talep token'ı ister).
PUBLIC = {
    ("GET", "/api/v1/health"),
    ("POST", "/api/v1/auth/register"),
    ("POST", "/api/v1/auth/login"),
    ("POST", "/api/v1/auth/refresh"),
}

STUDENT_ONLY = (
    "/api/v1/courses/search",
    "/api/v1/enrollments",
    "/api/v1/me/enrollments",
    "/api/v1/me/schedule",
    "/api/v1/me/attendance",
    "/api/v1/me/active-session",
    "/api/v1/me/device-transfer",
    "/api/v1/attendance/scan",
)

SUPER_ONLY = {
    ("POST", "/api/v1/admin/terms"),
    ("PUT", "/api/v1/admin/terms/{term_id}"),
    ("POST", "/api/v1/super/teachers"),
    ("GET", "/api/v1/super/teachers"),
}


def _routes() -> list[tuple[str, str]]:
    # OpenAPI şeması tüm HTTP uçlarını (iç içe router'lar dahil) listeler.
    paths: dict[str, dict[str, Any]] = app.openapi()["paths"]
    return sorted((method.upper(), path) for path, ops in paths.items() for method in ops)


def _url(path: str) -> str:
    # Testteki istemcinin base_url'i /api/v1; yol parametreleri var olmayan bir kimlikle doldurulur.
    return re.sub(r"\{[^}]+\}", "999999", path.removeprefix("/api/v1"))


# Token'ı servis içinde doğrulanan uçlar: geçerli gövdeyle çağrılmalı (yoksa önce 422 döner).
BODIES = {("POST", "/api/v1/devices/change-requests"): {"message": "Yeni telefon"}}


async def _call(client: AsyncClient, method: str, path: str, headers: Headers | None = None) -> Any:
    body = BODIES.get((method, path), {})
    return await client.request(method, _url(path), headers=headers, json=body)


async def test_every_private_endpoint_requires_auth(client: AsyncClient) -> None:
    private = [r for r in _routes() if r not in PUBLIC]
    assert len(private) > 40  # uç listesi gerçekten okundu
    for method, path in private:
        r = await _call(client, method, path)
        assert r.status_code == 401, (method, path, r.text)
        assert code(r) == "UNAUTHORIZED"

        # Sahte / imzası bozuk token da reddedilir
        r = await _call(client, method, path, {"Authorization": "Bearer not.a.jwt"})
        assert r.status_code == 401, (method, path)


async def test_role_boundaries(client: AsyncClient, make_user: MakeUser, login_as: LoginAs) -> None:
    student = await login_as(await make_user())
    teacher = await login_as(await make_user(UserRole.ADMIN))
    routes = _routes()

    teacher_only = [(m, p) for m, p in routes if p.startswith(("/api/v1/admin", "/api/v1/super"))]
    for method, path in teacher_only:
        r = await _call(client, method, path, student)
        assert r.status_code == 403, (method, path, r.text)

    for method, path in SUPER_ONLY:
        r = await _call(client, method, path, teacher)
        assert r.status_code == 403, (method, path, r.text)

    for method, path in routes:
        if path.startswith(STUDENT_ONLY):
            r = await _call(client, method, path, teacher)
            assert r.status_code == 403, (method, path, r.text)


async def test_teacher_cannot_touch_another_teachers_course(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    """Başka öğretmenin dersi yokmuş gibi davranılır (404): varlığı da sızmaz."""
    c = world.client
    other = await login_as(await make_user(UserRole.ADMIN))
    course_id = world.course["id"]
    section_id = world.section_id
    session = await world.start()
    await world.scan(world.students[0], world.qr(session))
    records = (
        await c.get(f"/admin/sessions/{session['id']}/records", headers=world.teacher)
    ).json()
    record_id = records[0]["record_id"]

    attempts = [
        ("GET", f"/admin/courses/{course_id}", None),
        ("PUT", f"/admin/courses/{course_id}", {"code": "MAT101", "name": "Ele geçirildi"}),
        ("DELETE", f"/admin/courses/{course_id}", None),
        ("POST", f"/admin/courses/{course_id}/sections", course_body()["section"]),
        ("PUT", f"/admin/sections/{section_id}", course_body()["section"]),
        ("DELETE", f"/admin/sections/{section_id}", None),
        ("GET", f"/admin/sections/{section_id}/students", None),
        ("GET", f"/admin/sections/{section_id}/sessions", None),
        ("POST", "/admin/sessions", {"section_id": section_id, "duration_min": 5}),
        ("GET", f"/admin/sessions/{session['id']}", None),
        ("GET", f"/admin/sessions/{session['id']}/records", None),
        ("POST", f"/admin/sessions/{session['id']}/close", None),
        ("PATCH", f"/admin/records/{record_id}", {"status": "absent"}),
        ("GET", f"/admin/export?course_id={course_id}&format=csv", None),
    ]
    for method, url, body in attempts:
        r = await c.request(method, url, json=body, headers=other)
        assert r.status_code == 404, (method, url, r.text)

    # Başka öğretmenin listesinde ve programında da görünmez
    assert (await c.get("/admin/courses", headers=other)).json() == []
    assert (await c.get("/admin/schedule", headers=other)).json() == []

    # Canlı akış da kapalı
    token = other["Authorization"].removeprefix("Bearer ")
    async with ASGIWebSocketTransport(app) as transport:
        ws_client = AsyncClient(transport=transport, base_url="http://test/api/v1")
        with pytest.raises(WebSocketDisconnect) as exc:
            url = f"/ws/sessions/{session['id']}?token={token}"
            ws: AsyncWebSocketSession
            async with aconnect_ws(url, ws_client) as ws:
                await ws.receive_json()
        assert exc.value.code == 4404

    # Hiçbir şey değişmedi
    detail = (await c.get(f"/admin/sessions/{session['id']}", headers=world.teacher)).json()
    assert detail["status"] == "open"
    assert detail["present_count"] == 1
    course = (await c.get(f"/admin/courses/{course_id}", headers=world.teacher)).json()
    assert course["name"] == "Matematik I"


async def test_student_sees_only_own_data(world: World) -> None:
    c = world.client
    first, second = world.students[:2]
    mine = (await c.get("/me/enrollments", headers=first)).json()
    enrollment_id = mine[0]["id"]

    r = await c.delete(f"/enrollments/{enrollment_id}", headers=second)
    assert r.status_code == 404
    assert len((await c.get("/me/enrollments", headers=first)).json()) == 1

    # Başka bir öğretmenin, kayıtlı olunmayan dersinin devam bilgisi görülemez
    r = await c.get("/me/attendance/999999", headers=first)
    assert r.status_code == 404


async def test_student_token_needs_its_device(world: World) -> None:
    """Çalınan access token başka bir cihazdan (X-Install-Id olmadan/farklı) kullanılamaz."""
    student = world.students[0]
    stolen = {"Authorization": student["Authorization"]}
    for headers in (stolen, {**stolen, "X-Install-Id": "install-attacker-01"}):
        r = await world.client.get("/me/enrollments", headers=headers)
        assert r.status_code == 403
        assert code(r) == "DEVICE_MISMATCH"


async def test_register_is_rate_limited(
    client: AsyncClient, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(get_settings(), "register_limit_per_ip", 3)

    def body(n: int) -> dict[str, str]:
        return {
            "first_name": "Ali",
            "last_name": "Veli",
            "student_no": f"2026{n:04d}",
            "email": f"ali{n}@uni.edu.tr",
            "password": "yeterince-uzun",
        }

    for n in range(2):
        assert (await client.post("/auth/register", json=body(n))).status_code == 201
    # Başarısız (ör. alınmış e-posta) denemeler de sayılır
    assert (await client.post("/auth/register", json=body(0))).status_code == 409
    r = await client.post("/auth/register", json=body(3))
    assert r.status_code == 429
    assert code(r) == "RATE_LIMITED"


async def test_device_transfer_requests_are_rate_limited(world: World) -> None:
    student = world.students[0]
    limit = get_settings().device_request_limit_per_user
    for _ in range(limit):
        r = await world.client.post(
            "/me/device-transfer", json={"message": "Telefonum bozuldu"}, headers=student
        )
        assert r.status_code == 201, r.text
    r = await world.client.post(
        "/me/device-transfer", json={"message": "Telefonum bozuldu"}, headers=student
    )
    assert r.status_code == 429


@pytest.mark.parametrize(
    ("url", "body"),
    [
        # Aşırı uzun / beklenmeyen girdiler doğrulamada durur, veritabanına ulaşmaz
        ("/attendance/scan", {"qr_payload": "Y" * 10_000}),
        ("/attendance/scan", {"qr_payload": "YKL1|1|1|' OR 1=1 --"}),
        ("/attendance/scan", {"qr_payload": 12}),
        ("/me/device-transfer", {"message": "x" * 5_000}),
        ("/enrollments", {"section_id": "1; DROP TABLE users"}),
    ],
)
async def test_input_validation(world: World, url: str, body: dict[str, Any]) -> None:
    r = await world.client.post(url, json=body, headers=world.students[0])
    assert r.status_code in (400, 422), r.text
    assert r.json()["error"]["code"] in ("VALIDATION_ERROR", "QR_INVALID")


async def test_course_search_rejects_patterns(world: World) -> None:
    r = await world.client.get("/courses/search", params={"code": "%"}, headers=world.students[0])
    assert r.status_code == 422


async def test_docs_hidden_in_production(monkeypatch: pytest.MonkeyPatch) -> None:
    from app.main import create_app

    monkeypatch.setenv("ENVIRONMENT", "production")
    monkeypatch.setenv("JWT_SECRET", "x" * 40)
    get_settings.cache_clear()
    try:
        prod = create_app()
    finally:
        monkeypatch.undo()
        get_settings.cache_clear()
    async with AsyncClient(transport=ASGITransport(app=prod), base_url="http://test") as c:
        assert (await c.get("/docs")).status_code == 404
        assert (await c.get("/openapi.json")).status_code == 404

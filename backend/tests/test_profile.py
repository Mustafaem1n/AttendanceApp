from typing import Any

import pytest
from httpx import AsyncClient

from app.core.config import get_settings
from app.models import UserRole
from tests.conftest import PASSWORD, LoginAs, MakeUser
from tests.fixtures_attendance import World
from tests.test_courses import code

NEW = {
    "install_id": "install-new-phone",
    "hardware_id": "hw-new-phone",
    "platform": "ios",
    "model": "iPhone 17",
}


class Student:
    """Dersin öğrencisi; eski cihazdan (login_as) giriş yapmış."""

    def __init__(self, client: AsyncClient, user: Any, headers: dict[str, str]) -> None:
        self.client, self.user, self.headers = client, user, headers

    async def login(self, device: dict[str, Any], password: str = PASSWORD) -> Any:
        return await self.client.post(
            "/auth/login", json={"identifier": self.user.email, "password": password, **device}
        )

    async def logout(self) -> None:
        # Eski cihazdaki oturumu kapatmak için yeniden giriş yapıp çıkış yaparız
        r = await self.login({"install_id": self.headers["X-Install-Id"], "platform": "android"})
        tokens = r.json()
        await self.client.post(
            "/auth/logout",
            json={"refresh_token": tokens["refresh_token"]},
            headers={
                "Authorization": f"Bearer {tokens['access_token']}",
                "X-Install-Id": self.headers["X-Install-Id"],
            },
        )

    async def request_transfer(self, message: str = "Yeni telefon aldım") -> Any:
        return await self.client.post(
            "/me/device-transfer", json={"message": message}, headers=self.headers
        )


@pytest.fixture
async def student(world: World, make_user: MakeUser, login_as: LoginAs) -> Student:
    user = await make_user()
    headers = await login_as(user)
    r = await world.client.post(
        "/enrollments", json={"section_id": world.section_id}, headers=headers
    )
    assert r.status_code == 201
    return Student(world.client, user, headers)


@pytest.fixture
async def super_admin(make_user: MakeUser, login_as: LoginAs) -> dict[str, str]:
    return await login_as(await make_user(UserRole.SUPER_ADMIN))


async def _pending_for(world: World, headers: dict[str, str], student: Student) -> dict[str, Any]:
    pending = (
        await world.client.get("/admin/device-requests?status=pending", headers=headers)
    ).json()
    [req] = [p for p in pending if p["student"]["id"] == student.user.id]
    return dict(req)


async def _approve(world: World, student: Student, admin: dict[str, str]) -> dict[str, Any]:
    """İzin talebini super admin onaylar (FR-17)."""
    req = await _pending_for(world, admin, student)
    r = await world.client.post(f"/admin/device-requests/{req['id']}/approve", headers=admin)
    assert r.status_code == 204
    return req


# --- Cihaz değiştirme izni ------------------------------------------------------------


async def test_transfer_flow(world: World, student: Student, super_admin: dict[str, str]) -> None:
    r = await student.request_transfer()
    assert r.status_code == 201
    assert (r.json()["kind"], r.json()["status"], r.json()["new_device"]) == (
        "transfer",
        "pending",
        None,
    )

    req = await _approve(world, student, super_admin)
    assert (req["kind"], req["message"], req["new_device"]) == (
        "transfer",
        "Yeni telefon aldım",
        None,
    )
    assert req["old_device"]["platform"] == "android"

    # Onaydan sonra eski cihaz çalışmaya devam eder
    assert (await world.client.get("/auth/me", headers=student.headers)).status_code == 200
    mine = (await world.client.get("/me/device-transfer", headers=student.headers)).json()
    assert (mine["status"], mine["used_at"]) == ("approved", None)

    # Aynı anda tek cihaz: eski cihazdan çıkış yapılmadan yeni cihazdan girilemez
    r = await student.login(NEW)
    assert (r.status_code, code(r)) == (403, "LOGOUT_REQUIRED")

    await student.logout()
    r = await student.login(NEW)
    assert r.status_code == 200
    new_tokens = r.json()
    new_headers = {
        "Authorization": f"Bearer {new_tokens['access_token']}",
        "X-Install-Id": NEW["install_id"],
    }
    me = (await world.client.get("/auth/me", headers=new_headers)).json()
    assert me["device"]["model"] == "iPhone 17"

    # Eski cihazın token'ları geçersiz, eski cihazdan giriş artık reddedilir
    assert code(await world.client.get("/auth/me", headers=student.headers)) == "TOKEN_REVOKED"
    r = await student.login({"install_id": student.headers["X-Install-Id"], "platform": "android"})
    assert code(r) == "DEVICE_MISMATCH"

    # İzin tek seferlik: kullanıldı, üçüncü cihaz yine talep ister
    mine = (await world.client.get("/me/device-transfer", headers=new_headers)).json()
    assert mine["used_at"] is not None
    assert mine["new_device"] == {"platform": "ios", "model": "iPhone 17"}
    history = (
        await world.client.get(f"/admin/students/{student.user.id}/devices", headers=world.teacher)
    ).json()
    assert (history[0]["model"], history[0]["is_active"]) == ("iPhone 17", True)
    await world.client.post(
        "/auth/logout", json={"refresh_token": new_tokens["refresh_token"]}, headers=new_headers
    )
    r = await student.login({**NEW, "install_id": "install-third-01", "hardware_id": "hw-3"})
    assert code(r) == "DEVICE_MISMATCH"


async def test_transfer_rules(world: World, student: Student, super_admin: dict[str, str]) -> None:
    r = await student.request_transfer("   ")
    assert code(r) == "VALIDATION_ERROR"
    r = await student.request_transfer("x" * 301)
    assert code(r) == "VALIDATION_ERROR"

    first = (await student.request_transfer("ilk")).json()
    second = (await student.request_transfer("güncel sebep")).json()
    assert second["id"] == first["id"]  # bekleyen talep güncellenir
    assert second["message"] == "güncel sebep"

    await _approve(world, student, super_admin)
    r = await student.request_transfer()
    assert (r.status_code, code(r)) == (409, "TRANSFER_ALREADY_APPROVED")

    # Öğretmen bu uca erişemez
    r = await world.client.post("/me/device-transfer", json={"message": "x"}, headers=world.teacher)
    assert r.status_code == 403


async def test_transfer_rejected_gives_no_grant(
    world: World, student: Student, super_admin: dict[str, str]
) -> None:
    await student.request_transfer()
    req = await _pending_for(world, super_admin, student)
    await world.client.post(f"/admin/device-requests/{req['id']}/reject", headers=super_admin)
    await student.logout()
    assert code(await student.login(NEW)) == "DEVICE_MISMATCH"
    mine = (await world.client.get("/me/device-transfer", headers=student.headers)).json()
    assert mine["status"] == "rejected"


async def test_transfer_to_other_students_device(
    world: World, student: Student, super_admin: dict[str, str], make_user: MakeUser
) -> None:
    other = await make_user()
    await world.client.post(
        "/auth/login", json={"identifier": other.email, "password": PASSWORD, **NEW}
    )
    await student.request_transfer()
    await _approve(world, student, super_admin)
    await student.logout()
    r = await student.login(NEW)
    assert code(r) == "DEVICE_TAKEN"
    # İzin harcanmadı
    mine = (await world.client.get("/me/device-transfer", headers=student.headers)).json()
    assert mine["used_at"] is None


async def test_pending_new_device_request_blocks_transfer(world: World, student: Student) -> None:
    r = await student.login(NEW)
    token = r.json()["error"]["details"]["device_request_token"]
    await world.client.post(
        "/devices/change-requests",
        json={"message": "telefonum çalındı"},
        headers={"Authorization": f"Bearer {token}", "X-Install-Id": NEW["install_id"]},
    )
    r = await student.request_transfer()
    assert (r.status_code, code(r)) == (409, "DEVICE_REQUEST_PENDING")


async def test_relogin_closes_previous_session_on_same_device(student: Student) -> None:
    """Cihaz başına tek oturum: çıkış yapmadan silinen uygulama izni kilitlemez."""
    device = {"install_id": student.headers["X-Install-Id"], "platform": "android"}
    first = (await student.login(device)).json()
    await student.login(device)
    r = await student.client.post(
        "/auth/refresh",
        json={"refresh_token": first["refresh_token"]},
        headers={"X-Install-Id": device["install_id"]},
    )
    assert r.status_code == 401


# --- Şifre ve e-posta -----------------------------------------------------------------


async def test_change_password(client: AsyncClient, make_user: MakeUser, login_as: LoginAs) -> None:
    user = await make_user(UserRole.ADMIN)
    headers = await login_as(user)

    r = await client.put(
        "/me/password",
        json={"current_password": "yanlis-sifre", "new_password": "yeni-sifre-123"},
        headers=headers,
    )
    assert (r.status_code, code(r)) == (400, "WRONG_PASSWORD")
    r = await client.put(
        "/me/password", json={"current_password": PASSWORD, "new_password": "kisa"}, headers=headers
    )
    assert code(r) == "VALIDATION_ERROR"

    r = await client.put(
        "/me/password",
        json={"current_password": PASSWORD, "new_password": "yeni-sifre-123"},
        headers=headers,
    )
    assert r.status_code == 200
    new_headers = {**headers, "Authorization": f"Bearer {r.json()['access_token']}"}
    # Diğer oturumlar kapanır, yeni token çalışır
    assert code(await client.get("/auth/me", headers=headers)) == "TOKEN_REVOKED"
    assert (await client.get("/auth/me", headers=new_headers)).status_code == 200

    login = {"identifier": user.email, "install_id": "install-web-0009", "platform": "web"}
    r = await client.post("/auth/login", json={**login, "password": PASSWORD})
    assert code(r) == "INVALID_CREDENTIALS"
    r = await client.post("/auth/login", json={**login, "password": "yeni-sifre-123"})
    assert r.status_code == 200


async def test_wrong_password_attempts_are_limited(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(get_settings(), "login_limit_per_identifier", 3)
    headers = await login_as(await make_user())
    body = {"current_password": "yanlis", "new_password": "yeni-sifre-123"}
    for _ in range(3):
        assert code(await client.put("/me/password", json=body, headers=headers)) == (
            "WRONG_PASSWORD"
        )
    r = await client.put("/me/password", json=body, headers=headers)
    assert (r.status_code, code(r)) == (429, "RATE_LIMITED")


async def test_change_email(client: AsyncClient, make_user: MakeUser, login_as: LoginAs) -> None:
    user = await make_user()
    taken = await make_user()
    headers = await login_as(user)

    r = await client.put(
        "/me/email",
        json={"current_password": "yanlis", "email": "yeni@uni.edu.tr"},
        headers=headers,
    )
    assert code(r) == "WRONG_PASSWORD"
    r = await client.put(
        "/me/email", json={"current_password": PASSWORD, "email": taken.email}, headers=headers
    )
    assert (r.status_code, code(r)) == (409, "EMAIL_TAKEN")
    r = await client.put(
        "/me/email", json={"current_password": PASSWORD, "email": "gecersiz"}, headers=headers
    )
    assert code(r) == "VALIDATION_ERROR"

    r = await client.put(
        "/me/email",
        json={"current_password": PASSWORD, "email": "Yeni@Uni.edu.tr"},
        headers=headers,
    )
    assert r.json()["email"] == "yeni@uni.edu.tr"
    r = await client.post(
        "/auth/login",
        json={
            "identifier": "yeni@uni.edu.tr",
            "password": PASSWORD,
            "install_id": headers["X-Install-Id"],
            "platform": "android",
        },
    )
    assert r.status_code == 200


async def test_teacher_sees_transfer_but_cannot_decide(
    world: World, student: Student, super_admin: dict[str, str]
) -> None:
    """İzin talebi: öğretmen görür ama karar veremez; yalnızca super admin karar verir."""
    await student.request_transfer()

    seen = await _pending_for(world, world.teacher, student)
    assert (seen["kind"], seen["can_decide"]) == ("transfer", False)
    for action in ("approve", "reject"):
        r = await world.client.post(
            f"/admin/device-requests/{seen['id']}/{action}", headers=world.teacher
        )
        assert (r.status_code, code(r)) == (403, "SUPER_ADMIN_ONLY")

    assert (await _pending_for(world, super_admin, student))["can_decide"] is True
    await _approve(world, student, super_admin)
    decided = (await world.client.get("/admin/device-requests", headers=world.teacher)).json()
    assert [d["status"] for d in decided if d["student"]["id"] == student.user.id] == ["approved"]


async def test_teacher_still_decides_new_device_requests(world: World, student: Student) -> None:
    """Yeni cihazdan giriş talebine (FR-14) dersin öğretmeni karar vermeye devam eder."""
    r = await student.login(NEW)
    token = r.json()["error"]["details"]["device_request_token"]
    await world.client.post(
        "/devices/change-requests",
        json={"message": "telefonum çalındı"},
        headers={"Authorization": f"Bearer {token}", "X-Install-Id": NEW["install_id"]},
    )
    req = await _pending_for(world, world.teacher, student)
    assert (req["kind"], req["can_decide"]) == ("new_device", True)
    r = await world.client.post(
        f"/admin/device-requests/{req['id']}/approve", headers=world.teacher
    )
    assert r.status_code == 204

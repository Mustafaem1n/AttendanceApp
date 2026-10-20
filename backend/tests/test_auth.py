from typing import Any

from httpx import AsyncClient

from app.models import UserRole
from tests.conftest import PASSWORD, MakeUser


def device(
    install_id: str = "install-aaaa-1111",
    hardware_id: str | None = "hw-1",
    platform: str = "android",
) -> dict[str, Any]:
    return {
        "install_id": install_id,
        "hardware_id": hardware_id,
        "platform": platform,
        "model": "Pixel 9",
    }


async def login(client: AsyncClient, identifier: str, **dev: Any) -> Any:
    return await client.post(
        "/auth/login", json={"identifier": identifier, "password": PASSWORD, **device(**dev)}
    )


def code(response: Any) -> str:
    return str(response.json()["error"]["code"])


# --- Kayıt ---------------------------------------------------------------------------


async def test_register_student(client: AsyncClient) -> None:
    body = {
        "first_name": " Ayşe ",
        "last_name": "Yılmaz",
        "student_no": "20261234",
        "email": "Ayse@Ogr.Uni.edu.tr",
        "password": "12345678",
    }
    r = await client.post("/auth/register", json=body)
    assert r.status_code == 201
    data = r.json()
    assert data["role"] == "student"
    assert data["email"] == "ayse@ogr.uni.edu.tr"
    assert data["first_name"] == "Ayşe"
    assert "password_hash" not in data


async def test_register_duplicates(client: AsyncClient, make_user: MakeUser) -> None:
    await make_user(email="a@uni.edu.tr", student_no="111")
    base = {"first_name": "A", "last_name": "B", "password": "12345678"}

    r = await client.post(
        "/auth/register", json={**base, "email": "A@uni.edu.tr", "student_no": "222"}
    )
    assert (r.status_code, code(r)) == (409, "EMAIL_TAKEN")

    r = await client.post(
        "/auth/register", json={**base, "email": "b@uni.edu.tr", "student_no": "111"}
    )
    assert (r.status_code, code(r)) == (409, "STUDENT_NO_TAKEN")


async def test_register_validation(client: AsyncClient) -> None:
    r = await client.post(
        "/auth/register",
        json={
            "first_name": "",
            "last_name": "B",
            "student_no": "1",
            "email": "x",
            "password": "kisa",
        },
    )
    assert (r.status_code, code(r)) == (422, "VALIDATION_ERROR")
    fields = {d["field"] for d in r.json()["error"]["details"]}
    assert fields == {"first_name", "student_no", "email", "password"}


# --- Giriş & cihaz kilidi --------------------------------------------------------------


async def test_login_wrong_password(client: AsyncClient, make_user: MakeUser) -> None:
    user = await make_user()
    r = await client.post(
        "/auth/login", json={"identifier": user.email, "password": "yanlis-sifre", **device()}
    )
    assert (r.status_code, code(r)) == (401, "INVALID_CREDENTIALS")

    r = await client.post(
        "/auth/login", json={"identifier": "yok@uni.edu.tr", "password": PASSWORD, **device()}
    )
    assert (r.status_code, code(r)) == (401, "INVALID_CREDENTIALS")


async def test_first_login_binds_device(client: AsyncClient, make_user: MakeUser) -> None:
    user = await make_user()
    r = await login(client, user.student_no)  # öğrenci no ile giriş
    assert r.status_code == 200
    tokens = r.json()

    me = await client.get(
        "/auth/me",
        headers={
            "Authorization": f"Bearer {tokens['access_token']}",
            "X-Install-Id": "install-aaaa-1111",
        },
    )
    assert me.status_code == 200
    assert me.json()["device"]["platform"] == "android"


async def test_same_device_login_again(client: AsyncClient, make_user: MakeUser) -> None:
    user = await make_user()
    assert (await login(client, user.email)).status_code == 200
    assert (await login(client, user.email.upper())).status_code == 200


async def test_other_device_is_mismatch(client: AsyncClient, make_user: MakeUser) -> None:
    user = await make_user()
    await login(client, user.email)

    r = await login(client, user.email, install_id="install-bbbb-2222", hardware_id="hw-2")
    assert (r.status_code, code(r)) == (403, "DEVICE_MISMATCH")
    assert r.json()["error"]["details"]["device_request_token"]


async def test_reinstall_is_new_device(client: AsyncClient, make_user: MakeUser) -> None:
    """FR-13: aynı telefon (aynı hardware_id) ama yeni install_id → yeni cihaz sayılır."""
    user = await make_user()
    await login(client, user.email)

    r = await login(client, user.email, install_id="install-reinstall")
    assert code(r) == "DEVICE_MISMATCH"


async def test_device_taken_by_other_student(client: AsyncClient, make_user: MakeUser) -> None:
    a, b = await make_user(), await make_user()
    await login(client, a.email)

    r = await login(client, b.email)  # aynı install_id
    assert (r.status_code, code(r)) == (403, "DEVICE_TAKEN")

    # Uygulama silinip yüklendi (yeni install_id) ama telefon aynı (hardware_id)
    r = await login(client, b.email, install_id="install-new-0000")
    assert code(r) == "DEVICE_TAKEN"


async def test_logout_keeps_device_lock(client: AsyncClient, make_user: MakeUser) -> None:
    """FR-12: çıkış yapmak cihazı serbest bırakmaz."""
    a, b = await make_user(), await make_user()
    tokens = (await login(client, a.email)).json()
    r = await client.post(
        "/auth/logout",
        json={"refresh_token": tokens["refresh_token"]},
        headers={
            "Authorization": f"Bearer {tokens['access_token']}",
            "X-Install-Id": "install-aaaa-1111",
        },
    )
    assert r.status_code == 204

    assert code(await login(client, b.email)) == "DEVICE_TAKEN"
    assert (await login(client, a.email)).status_code == 200


async def test_student_web_not_allowed(client: AsyncClient, make_user: MakeUser) -> None:
    user = await make_user()
    r = await login(client, user.email, platform="web", hardware_id=None)
    assert code(r) == "PLATFORM_NOT_ALLOWED"


async def test_teacher_has_no_device_lock(client: AsyncClient, make_user: MakeUser) -> None:
    teacher = await make_user(UserRole.ADMIN)
    student = await make_user()
    await login(client, student.email)

    for dev in ({}, {"install_id": "install-web-1", "platform": "web", "hardware_id": None}):
        r = await login(client, teacher.email, **dev)
        assert r.status_code == 200
        me = await client.get(
            "/auth/me", headers={"Authorization": f"Bearer {r.json()['access_token']}"}
        )
        assert me.status_code == 200
        assert me.json()["device"] is None


# --- Korumalı istekler -------------------------------------------------------------------


async def test_protected_request_requires_matching_install_id(
    client: AsyncClient, make_user: MakeUser
) -> None:
    user = await make_user()
    access = (await login(client, user.email)).json()["access_token"]
    auth = {"Authorization": f"Bearer {access}"}

    assert code(await client.get("/auth/me", headers=auth)) == "DEVICE_MISMATCH"
    r = await client.get("/auth/me", headers={**auth, "X-Install-Id": "baska-cihaz"})
    assert (r.status_code, code(r)) == (403, "DEVICE_MISMATCH")
    assert code(await client.get("/auth/me")) == "UNAUTHORIZED"
    r = await client.get("/auth/me", headers={"Authorization": "Bearer bozuk"})
    assert (r.status_code, code(r)) == (401, "TOKEN_INVALID")


async def test_token_version_bump_revokes_tokens(
    client: AsyncClient, make_user: MakeUser, sessionmaker: Any
) -> None:
    """Cihaz değişikliği onayında token_version artar → eski token'lar anında geçersiz."""
    user = await make_user()
    tokens = (await login(client, user.email)).json()
    async with sessionmaker() as db:
        db_user = await db.get(type(user), user.id)
        db_user.token_version += 1
        await db.commit()

    headers = {
        "Authorization": f"Bearer {tokens['access_token']}",
        "X-Install-Id": "install-aaaa-1111",
    }
    assert code(await client.get("/auth/me", headers=headers)) == "TOKEN_REVOKED"
    r = await client.post(
        "/auth/refresh",
        json={"refresh_token": tokens["refresh_token"]},
        headers={"X-Install-Id": "install-aaaa-1111"},
    )
    assert code(r) == "TOKEN_REVOKED"


async def test_access_token_cannot_be_used_as_refresh(
    client: AsyncClient, make_user: MakeUser
) -> None:
    user = await make_user()
    tokens = (await login(client, user.email)).json()
    r = await client.post("/auth/refresh", json={"refresh_token": tokens["access_token"]})
    assert code(r) == "TOKEN_INVALID"
    r = await client.get(
        "/auth/me",
        headers={
            "Authorization": f"Bearer {tokens['refresh_token']}",
            "X-Install-Id": "install-aaaa-1111",
        },
    )
    assert code(r) == "TOKEN_INVALID"


# --- Refresh & logout ------------------------------------------------------------------


async def test_refresh_rotation_and_reuse_detection(
    client: AsyncClient, make_user: MakeUser
) -> None:
    user = await make_user()
    first = (await login(client, user.email)).json()
    hdr = {"X-Install-Id": "install-aaaa-1111"}

    r = await client.post(
        "/auth/refresh", json={"refresh_token": first["refresh_token"]}, headers=hdr
    )
    assert r.status_code == 200
    second = r.json()

    # Eski refresh token'ın tekrar kullanılması → tüm oturumlar düşer
    r = await client.post(
        "/auth/refresh", json={"refresh_token": first["refresh_token"]}, headers=hdr
    )
    assert code(r) == "TOKEN_REVOKED"
    r = await client.post(
        "/auth/refresh", json={"refresh_token": second["refresh_token"]}, headers=hdr
    )
    assert code(r) == "TOKEN_REVOKED"


async def test_refresh_requires_device(client: AsyncClient, make_user: MakeUser) -> None:
    user = await make_user()
    tokens = (await login(client, user.email)).json()
    r = await client.post(
        "/auth/refresh",
        json={"refresh_token": tokens["refresh_token"]},
        headers={"X-Install-Id": "baska-cihaz"},
    )
    assert code(r) == "DEVICE_MISMATCH"


async def test_logout_revokes_refresh_token(client: AsyncClient, make_user: MakeUser) -> None:
    user = await make_user()
    tokens = (await login(client, user.email)).json()
    hdr = {"Authorization": f"Bearer {tokens['access_token']}", "X-Install-Id": "install-aaaa-1111"}
    await client.post("/auth/logout", json={"refresh_token": tokens["refresh_token"]}, headers=hdr)
    r = await client.post(
        "/auth/refresh", json={"refresh_token": tokens["refresh_token"]}, headers=hdr
    )
    assert r.status_code == 401

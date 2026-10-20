from httpx import AsyncClient

from app.models import UserRole
from tests.conftest import PASSWORD, MakeUser

TEACHER = {
    "first_name": "Mehmet",
    "last_name": "Hoca",
    "email": "Hoca@Uni.edu.tr",
    "password": "ogretmen-123",
}


async def _token(client: AsyncClient, email: str) -> dict[str, str]:
    r = await client.post(
        "/auth/login",
        json={
            "identifier": email,
            "password": PASSWORD,
            "install_id": "install-web-0001",
            "platform": "web",
        },
    )
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


async def test_super_admin_creates_teacher(client: AsyncClient, make_user: MakeUser) -> None:
    sa = await make_user(UserRole.SUPER_ADMIN)
    headers = await _token(client, sa.email)

    r = await client.post("/super/teachers", json=TEACHER, headers=headers)
    assert r.status_code == 201
    assert r.json()["role"] == "admin"
    assert r.json()["email"] == "hoca@uni.edu.tr"

    r = await client.post("/super/teachers", json=TEACHER, headers=headers)
    assert r.json()["error"]["code"] == "EMAIL_TAKEN"

    r = await client.get("/super/teachers", headers=headers)
    assert [t["email"] for t in r.json()] == ["hoca@uni.edu.tr"]

    # Yeni öğretmen web'den giriş yapabilir
    r = await client.post(
        "/auth/login",
        json={
            "identifier": "hoca@uni.edu.tr",
            "password": "ogretmen-123",
            "install_id": "install-web-0002",
            "platform": "web",
        },
    )
    assert r.status_code == 200


async def test_only_super_admin_can_create_teacher(
    client: AsyncClient, make_user: MakeUser
) -> None:
    teacher = await make_user(UserRole.ADMIN)
    r = await client.post(
        "/super/teachers", json=TEACHER, headers=await _token(client, teacher.email)
    )
    assert (r.status_code, r.json()["error"]["code"]) == (403, "FORBIDDEN")

    r = await client.post("/super/teachers", json=TEACHER)
    assert r.status_code == 401

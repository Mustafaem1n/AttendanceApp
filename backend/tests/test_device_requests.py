import asyncio
from collections import Counter
from typing import Any

from httpx import AsyncClient

from app.models import UserRole
from tests.conftest import PASSWORD, LoginAs, MakeUser

OLD = {
    "install_id": "install-old-0001",
    "hardware_id": "hw-old",
    "platform": "android",
    "model": "Eski Telefon",
}
NEW = {
    "install_id": "install-new-0002",
    "hardware_id": "hw-new",
    "platform": "ios",
    "model": "iPhone 17",
}


async def login(
    client: AsyncClient, identifier: str, device: dict[str, Any], password: str = PASSWORD
) -> Any:
    return await client.post(
        "/auth/login", json={"identifier": identifier, "password": password, **device}
    )


def code(r: Any) -> str:
    return str(r.json()["error"]["code"])


def bearer(token: str, install_id: str | None = None) -> dict[str, str]:
    headers = {"Authorization": f"Bearer {token}"}
    if install_id:
        headers["X-Install-Id"] = install_id
    return headers


class Scenario:
    """Eski cihaza bağlı öğrenci + yeni cihazdan gelen talep + super admin."""

    def __init__(self, client: AsyncClient, suffix: str = "") -> None:
        self.client = client
        # Aynı testte birden çok senaryo için cihazlar ayrıştırılır.
        self.old = {
            **OLD,
            "install_id": OLD["install_id"] + suffix,
            "hardware_id": OLD["hardware_id"] + suffix,
        }
        self.new = {
            **NEW,
            "install_id": NEW["install_id"] + suffix,
            "hardware_id": NEW["hardware_id"] + suffix,
        }

    async def setup(self, make_user: MakeUser) -> "Scenario":
        self.student = await make_user()
        self.old_tokens = (await login(self.client, self.student.email, self.old)).json()
        r = await login(self.client, self.student.email, self.new)
        assert code(r) == "DEVICE_MISMATCH"
        self.request_token = r.json()["error"]["details"]["device_request_token"]
        sa = await make_user(UserRole.SUPER_ADMIN)
        sa_login = await login(
            self.client, sa.email, {"install_id": "web-sa-0001", "platform": "web"}
        )
        self.admin = bearer(sa_login.json()["access_token"])
        return self

    async def send(self, message: str = "Telefonum bozuldu") -> Any:
        return await self.client.post(
            "/devices/change-requests",
            json={"message": message},
            headers=bearer(self.request_token, self.new["install_id"]),
        )

    async def request_id(self) -> int:
        r = await self.client.get("/admin/device-requests?status=pending", headers=self.admin)
        [item] = [i for i in r.json() if i["student"]["id"] == self.student.id]
        return int(item["id"])


# --- Talep oluşturma ------------------------------------------------------------------


async def test_create_request(client: AsyncClient, make_user: MakeUser) -> None:
    s = await Scenario(client).setup(make_user)
    r = await s.send()
    assert r.status_code == 200
    data = r.json()
    assert data["request"]["status"] == "pending"
    assert data["request"]["new_device"] == {"platform": "ios", "model": "iPhone 17"}
    assert data["device_request_token"]  # durumu izlemek için uzun ömürlü token

    mine = await client.get(
        "/devices/change-requests/mine",
        headers=bearer(data["device_request_token"], NEW["install_id"]),
    )
    assert mine.json()["request"]["message"] == "Telefonum bozuldu"


async def test_resubmit_updates_pending_request(client: AsyncClient, make_user: MakeUser) -> None:
    s = await Scenario(client).setup(make_user)
    first = (await s.send("ilk")).json()["request"]
    second = (await s.send("güncel mesaj")).json()["request"]
    assert second["id"] == first["id"]
    assert second["message"] == "güncel mesaj"

    r = await client.get("/admin/device-requests", headers=s.admin)
    assert len(r.json()) == 1


async def test_login_while_pending(client: AsyncClient, make_user: MakeUser) -> None:
    s = await Scenario(client).setup(make_user)
    await s.send()
    r = await login(client, s.student.email, NEW)
    assert (r.status_code, code(r)) == (403, "DEVICE_REQUEST_PENDING")
    assert r.json()["error"]["details"]["device_request_token"]
    # Başka bir (üçüncü) cihazdan giriş hâlâ DEVICE_MISMATCH
    r = await login(client, s.student.email, {**NEW, "install_id": "install-third-03"})
    assert code(r) == "DEVICE_MISMATCH"


async def test_request_token_rules(client: AsyncClient, make_user: MakeUser) -> None:
    s = await Scenario(client).setup(make_user)
    url = "/devices/change-requests"

    r = await client.post(url, json={"message": "x"}, headers=bearer(s.request_token))
    assert code(r) == "DEVICE_MISMATCH"  # X-Install-Id yok
    r = await client.post(
        url, json={"message": "x"}, headers=bearer(s.request_token, "baska-cihaz-99")
    )
    assert code(r) == "DEVICE_MISMATCH"
    r = await client.post(
        url, json={"message": "x"}, headers=bearer(s.old_tokens["access_token"], OLD["install_id"])
    )
    assert code(r) == "TOKEN_INVALID"  # access token talep için kullanılamaz
    r = await client.post(url, json={"message": "x"})
    assert r.status_code == 401
    # device_request_token normal API'ler için kullanılamaz
    r = await client.get("/auth/me", headers=bearer(s.request_token, NEW["install_id"]))
    assert code(r) == "TOKEN_INVALID"


async def test_message_validation(client: AsyncClient, make_user: MakeUser) -> None:
    s = await Scenario(client).setup(make_user)
    for message in ["   ", "x" * 301]:
        r = await s.send(message)
        assert (r.status_code, code(r)) == (422, "VALIDATION_ERROR")
    assert (await s.send("x" * 300)).status_code == 200


async def test_request_from_device_of_other_student(
    client: AsyncClient, make_user: MakeUser
) -> None:
    s = await Scenario(client).setup(make_user)
    other = await make_user()
    await login(
        client, other.email, {**NEW, "install_id": "install-other-1", "hardware_id": "hw-other"}
    )
    # s.student, other'ın telefonundan (aynı hardware_id) talep göndermeye çalışıyor
    r = await login(
        client, s.student.email, {**NEW, "install_id": "install-x-2", "hardware_id": "hw-other"}
    )
    token = r.json()["error"]["details"]["device_request_token"]
    r = await client.post(
        "/devices/change-requests", json={"message": "x"}, headers=bearer(token, "install-x-2")
    )
    assert (r.status_code, code(r)) == (409, "DEVICE_TAKEN")


# --- Öğretmen / super admin tarafı ----------------------------------------------------


async def test_admin_list_shows_old_and_new_device(
    client: AsyncClient, make_user: MakeUser
) -> None:
    s = await Scenario(client).setup(make_user)
    await s.send()
    [item] = (await client.get("/admin/device-requests?status=pending", headers=s.admin)).json()
    assert item["student"]["student_no"] == s.student.student_no
    assert item["old_device"] == {"platform": "android", "model": "Eski Telefon"}
    assert item["new_device"] == {"platform": "ios", "model": "iPhone 17"}
    assert item["decided_by_name"] is None


async def test_approve_switches_device_and_revokes_old_tokens(
    client: AsyncClient, make_user: MakeUser
) -> None:
    s = await Scenario(client).setup(make_user)
    status_token = (await s.send()).json()["device_request_token"]
    rid = await s.request_id()

    r = await client.post(f"/admin/device-requests/{rid}/approve", headers=s.admin)
    assert r.status_code == 204

    # Eski cihazdaki access ve refresh token'lar anında geçersiz
    old_access = bearer(s.old_tokens["access_token"], OLD["install_id"])
    assert code(await client.get("/auth/me", headers=old_access)) == "TOKEN_REVOKED"
    r = await client.post(
        "/auth/refresh",
        json={"refresh_token": s.old_tokens["refresh_token"]},
        headers={"X-Install-Id": OLD["install_id"]},
    )
    assert code(r) == "TOKEN_REVOKED"

    # Eski cihazdan giriş artık reddedilir, yenisinden kabul edilir
    assert code(await login(client, s.student.email, OLD)) == "DEVICE_MISMATCH"
    new = await login(client, s.student.email, NEW)
    assert new.status_code == 200
    me = await client.get("/auth/me", headers=bearer(new.json()["access_token"], NEW["install_id"]))
    assert me.json()["device"]["model"] == "iPhone 17"

    # Öğrenci durumu görebilir
    mine = await client.get(
        "/devices/change-requests/mine", headers=bearer(status_token, NEW["install_id"])
    )
    assert mine.json()["request"]["status"] == "approved"

    # Cihaz geçmişi (FR-16)
    history = (await client.get(f"/admin/students/{s.student.id}/devices", headers=s.admin)).json()
    assert [(d["model"], d["is_active"]) for d in history] == [
        ("iPhone 17", True),
        ("Eski Telefon", False),
    ]
    assert history[1]["revoked_at"] is not None

    # Eski telefon artık serbest: başka bir öğrenci kullanabilir
    other = await make_user()
    assert (await login(client, other.email, OLD)).status_code == 200


async def test_reject(client: AsyncClient, make_user: MakeUser) -> None:
    s = await Scenario(client).setup(make_user)
    status_token = (await s.send()).json()["device_request_token"]
    rid = await s.request_id()

    assert (
        await client.post(f"/admin/device-requests/{rid}/reject", headers=s.admin)
    ).status_code == 204
    mine = await client.get(
        "/devices/change-requests/mine", headers=bearer(status_token, NEW["install_id"])
    )
    assert mine.json()["request"]["status"] == "rejected"

    # Eski cihaz çalışmaya devam eder
    old_access = bearer(s.old_tokens["access_token"], OLD["install_id"])
    assert (await client.get("/auth/me", headers=old_access)).status_code == 200
    # Yeni cihazdan giriş yine DEVICE_MISMATCH (bekleyen talep yok) → yeni talep gönderebilir
    r = await login(client, s.student.email, NEW)
    assert code(r) == "DEVICE_MISMATCH"
    s.request_token = r.json()["error"]["details"]["device_request_token"]
    second = (await s.send("tekrar deniyorum")).json()["request"]
    assert second["status"] == "pending"

    listed = (await client.get("/admin/device-requests", headers=s.admin)).json()
    assert [i["status"] for i in listed] == ["pending", "rejected"]
    assert listed[1]["decided_by_name"]


async def test_decided_request_cannot_be_decided_again(
    client: AsyncClient, make_user: MakeUser
) -> None:
    s = await Scenario(client).setup(make_user)
    await s.send()
    rid = await s.request_id()
    await client.post(f"/admin/device-requests/{rid}/reject", headers=s.admin)
    for action in ("approve", "reject"):
        r = await client.post(f"/admin/device-requests/{rid}/{action}", headers=s.admin)
        assert (r.status_code, code(r)) == (409, "REQUEST_ALREADY_DECIDED")
    r = await client.post("/admin/device-requests/99999/approve", headers=s.admin)
    assert r.status_code == 404


async def test_concurrent_decisions_first_wins(client: AsyncClient, make_user: MakeUser) -> None:
    """Çift onay ve onay/ret yarışında yalnızca ilk karar uygulanır."""
    for i, actions in enumerate(
        [("approve", "approve"), ("approve", "reject"), ("reject", "approve")]
    ):
        s = await Scenario(client, suffix=f"-{i}").setup(make_user)
        await s.send()
        rid = await s.request_id()
        results = await asyncio.gather(
            *[client.post(f"/admin/device-requests/{rid}/{a}", headers=s.admin) for a in actions]
        )
        assert Counter(r.status_code for r in results) == {204: 1, 409: 1}, actions

        history = (
            await client.get(f"/admin/students/{s.student.id}/devices", headers=s.admin)
        ).json()
        assert sum(d["is_active"] for d in history) == 1
        # Yeni cihaz bir kez bağlanmış olmalı (çift onayda iki kayıt oluşmamalı)
        assert len(history) <= 2


async def test_approve_fails_if_new_device_taken_meanwhile(
    client: AsyncClient, make_user: MakeUser
) -> None:
    s = await Scenario(client).setup(make_user)
    await s.send()
    rid = await s.request_id()

    # Talep beklerken telefon başka bir öğrenciye bağlandı
    other = await make_user()
    assert (await login(client, other.email, NEW)).status_code == 200

    r = await client.post(f"/admin/device-requests/{rid}/approve", headers=s.admin)
    assert (r.status_code, code(r)) == (409, "DEVICE_TAKEN")
    # Talep beklemede kalır, eski cihaz bozulmaz
    pending = (await client.get("/admin/device-requests?status=pending", headers=s.admin)).json()
    assert [p["id"] for p in pending] == [rid]
    old_access = bearer(s.old_tokens["access_token"], OLD["install_id"])
    assert (await client.get("/auth/me", headers=old_access)).status_code == 200


async def test_permissions(client: AsyncClient, make_user: MakeUser) -> None:
    s = await Scenario(client).setup(make_user)
    await s.send()
    rid = await s.request_id()

    # Öğrenci yönetim uçlarına erişemez
    student = bearer(s.old_tokens["access_token"], OLD["install_id"])
    r = await client.get("/admin/device-requests", headers=student)
    assert (r.status_code, code(r)) == (403, "FORBIDDEN")

    # Öğrencinin dersinde olmayan öğretmen talebi göremez ve karar veremez
    teacher = await make_user(UserRole.ADMIN)
    t = bearer(
        (
            await login(client, teacher.email, {"install_id": "web-t-0001", "platform": "web"})
        ).json()["access_token"]
    )
    assert (await client.get("/admin/device-requests", headers=t)).json() == []
    r = await client.post(f"/admin/device-requests/{rid}/approve", headers=t)
    assert r.status_code == 404
    r = await client.get(f"/admin/students/{s.student.id}/devices", headers=t)
    assert r.status_code == 404


async def test_course_teacher_sees_and_decides_request(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    """FR-14: talep, öğrencinin kayıtlı olduğu derslerin öğretmenlerine gider."""
    s = await Scenario(client).setup(make_user)
    student_headers = bearer(s.old_tokens["access_token"], OLD["install_id"])
    course_teacher = await login_as(await make_user(UserRole.ADMIN))
    other_teacher = await login_as(await make_user(UserRole.ADMIN))

    course = (
        await client.post(
            "/admin/courses",
            json={
                "code": "MAT101",
                "name": "Matematik",
                "section": {"slots": [{"weekday": 0, "start_time": "09:00", "end_time": "10:00"}]},
            },
            headers=course_teacher,
        )
    ).json()
    r = await client.post(
        "/enrollments", json={"section_id": course["sections"][0]["id"]}, headers=student_headers
    )
    assert r.status_code == 201
    await s.send()

    [item] = (await client.get("/admin/device-requests", headers=course_teacher)).json()
    assert item["student"]["id"] == s.student.id
    assert (await client.get("/admin/device-requests", headers=other_teacher)).json() == []
    r = await client.post(f"/admin/device-requests/{item['id']}/approve", headers=other_teacher)
    assert r.status_code == 404

    r = await client.post(f"/admin/device-requests/{item['id']}/approve", headers=course_teacher)
    assert r.status_code == 204
    history = (
        await client.get(f"/admin/students/{s.student.id}/devices", headers=course_teacher)
    ).json()
    assert len(history) == 2

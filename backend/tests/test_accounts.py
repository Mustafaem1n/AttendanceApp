"""Hesap yönetimi: şifre sıfırlama, hesabı devre dışı bırakma, kullanıcı arama."""

import re
from typing import Any

from httpx import AsyncClient
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncEngine

from app.models import UserRole
from app.services.accounts import temporary_password
from tests.conftest import PASSWORD, LoginAs, MakeUser
from tests.fixtures_attendance import World
from tests.test_courses import code


async def _login(client: AsyncClient, user: Any, password: str, install_id: str) -> Any:
    return await client.post(
        "/auth/login",
        json={
            "identifier": user.email,
            "password": password,
            "install_id": install_id,
            "platform": "android" if user.role is UserRole.STUDENT else "web",
        },
    )


def test_temporary_password_shape() -> None:
    passwords = {temporary_password() for _ in range(200)}
    assert len(passwords) == 200
    for p in passwords:
        assert re.fullmatch(r"[a-hjkmnp-z2-9]{4}-[a-hjkmnp-z2-9]{4}-[a-hjkmnp-z2-9]{4}", p)


async def test_teacher_resets_own_students_password(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    c = world.client
    student = await make_user(first_name="Unutkan")
    headers = await login_as(student)  # cihaz bağlanır, oturum açık
    await c.post("/enrollments", json={"section_id": world.section_id}, headers=headers)

    r = await c.post(f"/admin/users/{student.id}/reset-password", headers=world.teacher)
    assert r.status_code == 200, r.text
    temp = r.json()["temporary_password"]

    # Eski oturum kapandı, eski şifre geçmez, geçici şifreyle aynı cihazdan girilir
    assert (await c.get("/auth/me", headers=headers)).status_code == 401
    install_id = headers["X-Install-Id"]
    assert (await _login(c, student, PASSWORD, install_id)).status_code == 401
    r = await _login(c, student, temp, install_id)
    assert r.status_code == 200, r.text
    new = {"Authorization": f"Bearer {r.json()['access_token']}", "X-Install-Id": install_id}

    # Öğrenci geçici şifreyi Profil'den değiştirir
    r = await c.put(
        "/me/password",
        json={"current_password": temp, "new_password": "yeni-sifrem-123"},
        headers=new,
    )
    assert r.status_code == 200, r.text


async def test_teacher_cannot_reset_others(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    c = world.client
    outsider = await make_user()  # bu öğretmenin dersine kayıtlı değil
    other_teacher = await make_user(UserRole.ADMIN)
    sa = await make_user(UserRole.SUPER_ADMIN)
    me = (await c.get("/auth/me", headers=world.teacher)).json()

    for user_id in (outsider.id, other_teacher.id, sa.id):
        r = await c.post(f"/admin/users/{user_id}/reset-password", headers=world.teacher)
        assert r.status_code == 404, (user_id, r.text)
    r = await c.post(f"/admin/users/{me['id']}/reset-password", headers=world.teacher)
    assert code(r) == "CANNOT_MANAGE_SELF"

    # Öğrenci ve öğretmen kullanıcı yönetimi uçlarına erişemez
    student = world.students[0]
    r = await c.post(f"/admin/users/{outsider.id}/reset-password", headers=student)
    assert r.status_code == 403
    r = await c.put(
        f"/super/users/{outsider.id}/active", json={"is_active": False}, headers=world.teacher
    )
    assert r.status_code == 403


async def test_super_admin_resets_teacher(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs
) -> None:
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN))
    teacher = await make_user(UserRole.ADMIN)
    r = await client.post(f"/admin/users/{teacher.id}/reset-password", headers=sa)
    assert r.status_code == 200
    r = await _login(client, teacher, r.json()["temporary_password"], "browser-teacher-0001")
    assert r.status_code == 200


async def test_deactivate_and_reactivate(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    c = world.client
    sa_user = await make_user(UserRole.SUPER_ADMIN)
    sa = await login_as(sa_user)
    student = await make_user(first_name="Kapatılan")
    headers = await login_as(student)
    await c.put(
        "/devices/fcm-token",
        json={"token": "fid-kapatilan-0001", "platform": "android", "locale": "tr"},
        headers=headers,
    )

    r = await c.put(f"/super/users/{student.id}/active", json={"is_active": False}, headers=sa)
    assert r.status_code == 200, r.text
    assert r.json()["is_active"] is False

    # Oturum kapandı, giriş yapılamaz (doğru şifreyle bile), arama sonucunda görünür
    assert (await c.get("/auth/me", headers=headers)).status_code == 401
    r = await _login(c, student, PASSWORD, headers["X-Install-Id"])
    assert (r.status_code, code(r)) == (403, "ACCOUNT_DISABLED")
    found = (await c.get("/super/users", params={"q": "kapatılan"}, headers=sa)).json()
    assert [(u["id"], u["is_active"]) for u in found] == [(student.id, False)]

    # Yeniden etkinleştirilir; aynı cihazdan girer
    r = await c.put(f"/super/users/{student.id}/active", json={"is_active": True}, headers=sa)
    assert r.json()["is_active"] is True
    assert (await _login(c, student, PASSWORD, headers["X-Install-Id"])).status_code == 200

    # Kendini devre dışı bırakamaz
    r = await c.put(f"/super/users/{sa_user.id}/active", json={"is_active": False}, headers=sa)
    assert code(r) == "CANNOT_MANAGE_SELF"


async def test_search_users(client: AsyncClient, make_user: MakeUser, login_as: LoginAs) -> None:
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN))
    await make_user(first_name="Çağla", last_name="Öztürk", student_no="20260042")
    await make_user(UserRole.ADMIN, first_name="Çağla", last_name="Hoca", email="cagla@uni.edu.tr")
    await make_user(first_name="Ali", last_name="100%_Gerçek")

    async def names(**params: str) -> list[str]:
        r = await client.get("/super/users", params=params, headers=sa)
        assert r.status_code == 200, r.text
        return [f"{u['first_name']} {u['last_name']}" for u in r.json()]

    assert await names(q="çağla") == ["Çağla Hoca", "Çağla Öztürk"]
    assert await names(q="çağla öz") == ["Çağla Öztürk"]
    assert await names(q="20260042") == ["Çağla Öztürk"]
    assert await names(q="cagla@") == ["Çağla Hoca"]
    assert await names(q="çağla", role="admin") == ["Çağla Hoca"]
    # LIKE jokerleri düz karakter sayılır
    assert await names(q="%_") == ["Ali 100%_Gerçek"]
    assert await names(q="_") == ["Ali 100%_Gerçek"]


async def test_super_admin_deletes_student_with_all_data(
    world: World, make_user: MakeUser, login_as: LoginAs, engine: AsyncEngine
) -> None:
    c = world.client
    sa_user = await make_user(UserRole.SUPER_ADMIN)
    sa = await login_as(sa_user)
    student_headers = world.students[0]
    me = (await c.get("/auth/me", headers=student_headers)).json()
    student_id = me["id"]

    # Veri üret: yoklama kaydı + elle düzeltme (denetim izi), başarısız okutma, cihaz talebi
    session = await world.start()
    assert (await world.scan(student_headers, world.qr(session))).status_code == 200
    assert (await world.scan(student_headers, "bozuk")).status_code == 400
    records = (
        await c.get(f"/admin/sessions/{session['id']}/records", headers=world.teacher)
    ).json()
    mine = next(r for r in records if r["student"]["id"] == student_id)
    r = await c.patch(
        f"/admin/records/{mine['record_id']}", json={"status": "absent"}, headers=world.teacher
    )
    assert r.status_code == 200, r.text
    await c.post(
        "/me/device-transfer", json={"message": "Telefon bozuldu"}, headers=student_headers
    )

    # Öğretmen silemez; öğretmen hesabı silinemez
    r = await c.delete(f"/super/users/{student_id}", headers=world.teacher)
    assert r.status_code == 403
    teacher_id = (await c.get("/auth/me", headers=world.teacher)).json()["id"]
    r = await c.delete(f"/super/users/{teacher_id}", headers=sa)
    assert (r.status_code, code(r)) == (409, "ONLY_STUDENTS_DELETABLE")
    r = await c.delete(f"/super/users/{sa_user.id}", headers=sa)
    assert code(r) == "CANNOT_MANAGE_SELF"

    r = await c.delete(f"/super/users/{student_id}", headers=sa)
    assert r.status_code == 204, r.text
    assert (await c.delete(f"/super/users/{student_id}", headers=sa)).status_code == 404

    # Hiçbir tabloda öğrencinin izi kalmaz; oturum ve diğer öğrenciler etkilenmez
    tables = {
        "users": "id",
        "devices": "user_id",
        "device_change_requests": "user_id",
        "enrollments": "student_id",
        "attendance_records": "student_id",
        "scan_attempts": "student_id",
        "refresh_tokens": "user_id",
        "push_tokens": "user_id",
        "notifications_log": "user_id",
    }
    async with engine.connect() as conn:
        for table, column in tables.items():
            n = await conn.scalar(
                text(f"SELECT count(*) FROM {table} WHERE {column} = :id"),  # noqa: S608
                {"id": student_id},
            )
            assert n == 0, table
        audits = await conn.scalar(text("SELECT count(*) FROM attendance_audit"))
        assert audits == 0
    assert (await c.get("/auth/me", headers=student_headers)).status_code == 401
    detail = (await c.get(f"/admin/sessions/{session['id']}", headers=world.teacher)).json()
    assert detail["total_count"] == 2  # kalan iki öğrenci

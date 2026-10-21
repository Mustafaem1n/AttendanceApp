from collections.abc import Iterator, Sequence
from typing import Any

import pytest
from sqlalchemy import select

from app.models import NotificationLog, PushToken, UserRole
from app.services import notify
from tests.conftest import PASSWORD, LoginAs, MakeUser
from tests.fixtures_attendance import World


class Recorder:
    """Firebase yerine: gönderilen mesajları kaydeder; `invalid` token'lara INVALID döner."""

    def __init__(self) -> None:
        self.sent: list[notify.Message] = []
        self.invalid: set[str] = set()

    def send(self, messages: Sequence[notify.Message]) -> list[str | None]:
        self.sent.extend(messages)
        return [notify.INVALID if m.token in self.invalid else None for m in messages]

    def to(self, token: str) -> list[tuple[str, str]]:
        return [(m.title, m.body) for m in self.sent if m.token == token]


@pytest.fixture
def push() -> Iterator[Recorder]:
    recorder = Recorder()
    notify.set_sender(recorder)
    yield recorder
    notify.set_sender(None)


async def _register(
    world: World, headers: dict[str, str], token: str, locale: str = "tr", platform: str = "android"
) -> None:
    r = await world.client.put(
        "/devices/fcm-token",
        headers=headers,
        json={"token": token, "platform": platform, "locale": locale},
    )
    assert r.status_code == 204, r.text


async def _logs(sessionmaker: Any) -> list[tuple[str, str]]:
    async with sessionmaker() as db:
        rows = await db.execute(
            select(NotificationLog.type, NotificationLog.status).order_by(NotificationLog.id)
        )
        return [(t, s.value) for t, s in rows]


async def test_session_started(world: World, push: Recorder, sessionmaker: Any) -> None:
    """FR-55: yoklama başlayınca şubedeki öğrencilere; dil token'a göre."""
    await _register(world, world.students[0], "token-ogrenci-0-tr")
    await _register(world, world.students[1], "token-ogrenci-1-en", locale="en")
    s = await world.start()
    await notify.drain()

    assert push.to("token-ogrenci-0-tr") == [
        ("MAT101 yoklaması başladı", "QR kodu okutmak için dokun.")
    ]
    assert push.to("token-ogrenci-1-en") == [
        ("MAT101 attendance started", "Tap to scan the QR code.")
    ]
    msg = next(m for m in push.sent if m.token == "token-ogrenci-0-tr")
    assert msg.data == {"type": "session_started", "session_id": str(s["id"])}
    # Token'ı olmayan öğrenci: kayda "skipped"
    assert sorted(await _logs(sessionmaker)) == sorted(
        [("session_started", "sent")] * 2 + [("session_started", "skipped")]
    )


async def test_absence_thresholds(world: World, push: Recorder) -> None:
    """FR-82: hak 2 → ilk devamsızlıkta "1 hakkın kaldı", üçüncüsünde "aştın"."""
    await world.client.put(
        f"/admin/courses/{world.course['id']}",
        headers=world.teacher,
        json={"code": "MAT101", "name": "Matematik I", "absence_limit": 2},
    )
    await _register(world, world.students[0], "token-devamsiz")

    for _ in range(3):  # öğrenci 0 hiç okutmuyor
        s = await world.start()
        await world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
        world.clock.advance(days=7)
    await notify.drain()

    alerts = [b for t, b in push.to("token-devamsiz") if "devamsızlık" in t]
    assert alerts == [
        "MAT101 devamsızlık sınırına 1 hakkın kaldı.",
        "MAT101 devamsızlık sınırını aştın.",
    ]


async def test_absence_alert_on_manual_edit_and_no_limit(world: World, push: Recorder) -> None:
    await _register(world, world.students[0], "token-elle")
    s = await world.start()
    await world.scan(world.students[0], world.qr(s))
    await world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
    await notify.drain()
    assert [t for t, _ in push.to("token-elle") if "devamsızlık" in t] == []  # sınır yok

    await world.client.put(
        f"/admin/courses/{world.course['id']}",
        headers=world.teacher,
        json={"code": "MAT101", "name": "Matematik I", "absence_limit": 2},
    )
    roster = (
        await world.client.get(f"/admin/sessions/{s['id']}/records", headers=world.teacher)
    ).json()
    rec = next(r for r in roster if r["status"] == "present")
    await world.client.patch(
        f"/admin/records/{rec['record_id']}", json={"status": "absent"}, headers=world.teacher
    )
    await notify.drain()
    assert push.to("token-elle")[-1] == (
        "MAT101 devamsızlık uyarısı",
        "MAT101 devamsızlık sınırına 1 hakkın kaldı.",
    )


async def test_device_request_notifications(
    world: World, push: Recorder, make_user: MakeUser, login_as: LoginAs
) -> None:
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN, first_name="Sis"))
    await _register(world, world.teacher, "token-hoca", platform="ios")
    await _register(world, sa, "token-admin", platform="web")

    # Yeni cihazdan talep → dersin öğretmenine (FR-14)
    student = await make_user(first_name="Ali", last_name="Kaya")
    h = await login_as(student)
    await world.client.post("/enrollments", json={"section_id": world.section_id}, headers=h)
    new = {"install_id": "install-yeni-tel", "platform": "ios"}
    r = await world.client.post(
        "/auth/login", json={"identifier": student.email, "password": PASSWORD, **new}
    )
    token = r.json()["error"]["details"]["device_request_token"]
    await world.client.post(
        "/devices/change-requests",
        json={"message": "kayboldu", "fcm_token": "token-yeni-tel"},
        headers={"Authorization": f"Bearer {token}", "X-Install-Id": new["install_id"]},
    )
    await notify.drain()
    assert push.to("token-hoca") == [
        ("Cihaz değişikliği talebi", "Ali Kaya cihaz değişikliği talep etti.")
    ]
    assert push.to("token-admin") == []

    # Onay → öğrencinin yeni cihazına (talepte gönderdiği token); eski cihaz token'ı silinir
    await _register(world, h, "token-eski-tel")
    req = (
        await world.client.get("/admin/device-requests?status=pending", headers=world.teacher)
    ).json()[0]
    await world.client.post(f"/admin/device-requests/{req['id']}/approve", headers=world.teacher)
    await notify.drain()
    assert push.to("token-yeni-tel") == [
        ("Talebin onaylandı", "Cihaz değişikliği talebin onaylandı.")
    ]
    assert push.to("token-eski-tel") == []

    # İzin talebi (FR-17) → yalnızca super admin
    other = await make_user(first_name="Can", last_name="Demir")
    oh = await login_as(other)
    await world.client.post("/enrollments", json={"section_id": world.section_id}, headers=oh)
    await _register(world, oh, "token-can-0001")
    await world.client.post("/me/device-transfer", json={"message": "yeni telefon"}, headers=oh)
    await notify.drain()
    assert push.to("token-admin") == [
        ("Cihaz değişikliği talebi", "Can Demir cihaz değişikliği talep etti.")
    ]
    assert len(push.to("token-hoca")) == 1  # öğretmene yeni bildirim yok

    req = next(
        r
        for r in (
            await world.client.get("/admin/device-requests?status=pending", headers=sa)
        ).json()
        if r["kind"] == "transfer"
    )
    await world.client.post(f"/admin/device-requests/{req['id']}/reject", headers=sa)
    await notify.drain()
    assert push.to("token-can-0001") == [
        ("Talebin reddedildi", "Cihaz değişikliği talebin reddedildi.")
    ]


async def test_request_from_student_without_courses_goes_to_super_admin(
    world: World, push: Recorder, make_user: MakeUser, login_as: LoginAs
) -> None:
    sa = await login_as(await make_user(UserRole.SUPER_ADMIN))
    await _register(world, sa, "token-admin-2", platform="web")
    loner = await make_user()
    await login_as(loner)
    new = {"install_id": "install-yalniz-1", "platform": "android"}
    r = await world.client.post(
        "/auth/login", json={"identifier": loner.email, "password": PASSWORD, **new}
    )
    token = r.json()["error"]["details"]["device_request_token"]
    await world.client.post(
        "/devices/change-requests",
        json={"message": "x"},
        headers={"Authorization": f"Bearer {token}", "X-Install-Id": new["install_id"]},
    )
    await notify.drain()
    assert len(push.to("token-admin-2")) == 1


async def test_invalid_token_is_removed(world: World, push: Recorder, sessionmaker: Any) -> None:
    await _register(world, world.students[0], "token-silinmis")
    push.invalid.add("token-silinmis")
    await world.start()
    await notify.drain()
    async with sessionmaker() as db:
        assert await db.scalar(select(PushToken).where(PushToken.token == "token-silinmis")) is None
    assert ("session_started", "failed") in await _logs(sessionmaker)


async def test_without_firebase_everything_is_skipped(world: World, sessionmaker: Any) -> None:
    notify.set_sender(None)
    await _register(world, world.students[0], "token-firebase-yok")
    await world.start()
    await notify.drain()
    assert {s for _, s in await _logs(sessionmaker)} == {"skipped"}


async def test_token_moves_with_device_and_logout_removes_it(
    world: World, push: Recorder, sessionmaker: Any
) -> None:
    await _register(world, world.students[0], "token-paylasilan")
    await _register(world, world.students[1], "token-paylasilan")  # aynı token başka hesapta
    async with sessionmaker() as db:
        assert await db.scalar(select(PushToken.user_id)) is not None
        rows = (await db.scalars(select(PushToken))).all()
    assert len(rows) == 1  # devralındı

    me = world.students[1]
    r = await world.client.post(
        "/auth/logout",
        headers=me,
        json={"refresh_token": "gecersiz", "fcm_token": "token-paylasilan"},
    )
    assert r.status_code == 204
    async with sessionmaker() as db:
        assert (await db.scalars(select(PushToken))).all() == []


def test_firebase_sender_builds_messages_and_maps_errors(monkeypatch: pytest.MonkeyPatch) -> None:
    """Gerçek ağ olmadan: FCM mesajı doğru kurulur, geçersiz token INVALID'e çevrilir."""
    import firebase_admin
    from firebase_admin import credentials, messaging

    monkeypatch.setattr(credentials, "Certificate", lambda path: f"cert:{path}")
    monkeypatch.setattr(firebase_admin, "initialize_app", lambda cert, name: f"app:{name}")

    class Response:
        def __init__(self, exc: Exception | None) -> None:
            self.success, self.exception = exc is None, exc

    captured: list[Any] = []

    def send_each(batch: list[Any], app: Any) -> Any:
        captured.extend(batch)
        errors = {"gecersiz": messaging.UnregisteredError("x"), "patladi": ValueError("y")}
        return type("Batch", (), {"responses": [Response(errors.get(m.fid)) for m in batch]})

    monkeypatch.setattr(messaging, "send_each", send_each)
    sender = notify.FirebaseSender("/yol/servis.json")
    result = sender.send(
        [
            notify.Message(token, "Başlık", "Metin", {"type": "session_started"})
            for token in ("saglam", "gecersiz", "patladi")
        ]
    )
    assert result == [None, notify.INVALID, "error"]
    first = captured[0]
    assert first.fid == "saglam"
    assert (first.notification.title, first.notification.body) == ("Başlık", "Metin")
    assert first.data == {"type": "session_started", "title": "Başlık", "body": "Metin"}
    assert first.android.priority == "high"

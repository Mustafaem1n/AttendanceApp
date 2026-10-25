"""Öğrenci uygulaması: devam geçmişi (takvim) ve bildirim kutusu."""

from typing import Any

from sqlalchemy import update
from sqlalchemy.ext.asyncio import async_sessionmaker

from app.models import User
from app.services import notify
from tests.fixtures_attendance import World


async def test_attendance_history(world: World) -> None:
    c = world.client
    first, second = world.students[:2]
    s1 = await world.start()
    await world.scan(first, world.qr(s1))
    await c.post(f"/admin/sessions/{s1['id']}/close", headers=world.teacher)
    world.clock.advance(days=7)
    s2 = await world.start()
    await c.post(f"/admin/sessions/{s2['id']}/close", headers=world.teacher)

    r = await c.get("/me/attendance-history", headers=first)
    assert r.status_code == 200, r.text
    rows = r.json()
    assert [(x["session_id"], x["status"]) for x in rows] == [
        (s2["id"], "absent"),
        (s1["id"], "present"),
    ]
    assert rows[0]["course_code"] == "MAT101"

    # Öğretmen bu uca erişemez; her öğrenci yalnızca kendi kaydını görür
    assert (await c.get("/me/attendance-history", headers=world.teacher)).status_code == 403
    other = (await c.get("/me/attendance-history", headers=second)).json()
    assert [x["status"] for x in other] == ["absent", "absent"]


async def test_notification_inbox(world: World, sessionmaker: async_sessionmaker[Any]) -> None:
    c = world.client
    s = await world.start()  # şubedeki öğrencilere "yoklama başladı" (Firebase yok → skipped)
    await notify.drain()

    r = await c.get("/me/notifications", headers=world.students[0])
    assert r.status_code == 200, r.text
    items = r.json()
    assert [(x["type"], x["title"]) for x in items] == [
        ("session_started", "MAT101 yoklaması başladı")
    ]
    assert items[0]["data"] == {"session_id": str(s["id"])}

    # Kullanıcının diline göre
    me = (await c.get("/auth/me", headers=world.students[0])).json()
    async with sessionmaker() as db:
        await db.execute(update(User).where(User.id == me["id"]).values(locale="en"))
        await db.commit()
    items = (await c.get("/me/notifications", headers=world.students[0])).json()
    assert items[0]["title"] == "MAT101 attendance started"

    # Öğretmenin kutusu boş (yoklamayı kendisi başlattı)
    assert (await c.get("/me/notifications", headers=world.teacher)).json() == []
    assert (
        await c.get("/me/notifications", params={"limit": 0}, headers=world.teacher)
    ).status_code == 422

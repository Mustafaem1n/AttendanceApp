"""Yarış durumları: kilit, uygulama katmanındaki kontrollere değil DB'ye dayanmalı."""

import asyncio
from collections import Counter
from typing import Any

from httpx import AsyncClient
from sqlalchemy import func, select

from app.models import Device
from tests.conftest import PASSWORD, MakeUser

ROUNDS = 5


def _login(client: AsyncClient, identifier: str, install_id: str, hardware_id: str) -> Any:
    return client.post(
        "/auth/login",
        json={
            "identifier": identifier,
            "password": PASSWORD,
            "install_id": install_id,
            "hardware_id": hardware_id,
            "platform": "android",
        },
    )


def _outcome(r: Any) -> str:
    return "OK" if r.status_code == 200 else str(r.json()["error"]["code"])


async def _active_devices(sessionmaker: Any) -> int:
    async with sessionmaker() as db:
        return int(await db.scalar(select(func.count()).where(Device.is_active)))


async def test_two_students_same_device_concurrently(
    client: AsyncClient, make_user: MakeUser, sessionmaker: Any
) -> None:
    for i in range(ROUNDS):
        a, b = await make_user(), await make_user()
        install = f"install-race-{i}"
        results = await asyncio.gather(
            _login(client, a.email, install, f"hw-a-{i}"),
            _login(client, b.email, install, f"hw-b-{i}"),
        )
        assert Counter(map(_outcome, results)) == {"OK": 1, "DEVICE_TAKEN": 1}
    assert await _active_devices(sessionmaker) == ROUNDS


async def test_same_student_two_devices_concurrently(
    client: AsyncClient, make_user: MakeUser, sessionmaker: Any
) -> None:
    for i in range(ROUNDS):
        user = await make_user()
        results = await asyncio.gather(
            _login(client, user.email, f"install-x-{i}", f"hw-x-{i}"),
            _login(client, user.email, f"install-y-{i}", f"hw-y-{i}"),
        )
        assert Counter(map(_outcome, results)) == {"OK": 1, "DEVICE_MISMATCH": 1}
    assert await _active_devices(sessionmaker) == ROUNDS

import contextlib
from collections.abc import AsyncIterator
from contextlib import AbstractAsyncContextManager
from typing import Any

import pytest
from httpx import AsyncClient
from httpx_ws import AsyncWebSocketSession, WebSocketDisconnect, aconnect_ws
from httpx_ws.transport import ASGIWebSocketTransport

from app.main import app
from app.models import UserRole
from tests.conftest import LoginAs, MakeUser
from tests.fixtures_attendance import World


@contextlib.asynccontextmanager
async def ws_client() -> AsyncIterator[AsyncClient]:
    """WebSocket destekli ASGI istemcisi. Aynı task içinde açılıp kapanmalı (anyio)."""
    async with AsyncClient(
        transport=ASGIWebSocketTransport(app=app), base_url="http://test/api/v1"
    ) as c:
        yield c


def connect(url: str, client: AsyncClient) -> AbstractAsyncContextManager[AsyncWebSocketSession]:
    return aconnect_ws(url, client)


def _token(headers: dict[str, str]) -> str:
    return headers["Authorization"].removeprefix("Bearer ")


async def test_live_feed(world: World) -> None:
    s = await world.start()
    url = f"/ws/sessions/{s['id']}?token={_token(world.teacher)}"
    async with ws_client() as c, connect(url, c) as ws:
        snapshot: dict[str, Any] = await ws.receive_json()
        assert snapshot["type"] == "snapshot"
        assert (snapshot["present_count"], snapshot["total_count"]) == (0, 3)
        assert "session_secret" not in snapshot

        await world.scan(world.students[0], world.qr(s))
        event = await ws.receive_json()
        assert event["type"] == "scan"
        assert (event["present_count"], event["total_count"]) == (1, 3)
        assert event["participant"]["first_name"] == "Ad"

        await world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
        event = await ws.receive_json()
        assert event == {"type": "closed", "present_count": 1, "total_count": 3}


@pytest.mark.parametrize(
    ("who", "expected"),
    [
        ("none", (4401, "UNAUTHORIZED")),
        ("garbage", (4401, "TOKEN_INVALID")),
        ("other_teacher", (4404, "NOT_FOUND")),
        ("student", (4403, "DEVICE_MISMATCH")),  # öğrenci token'ı cihaz kontrolüne takılır
    ],
)
async def test_feed_rejects_unauthorized(
    world: World, make_user: MakeUser, login_as: LoginAs, who: str, expected: tuple[int, str]
) -> None:
    s = await world.start()
    tokens = {
        "none": "",
        "garbage": "bozuk",
        "other_teacher": _token(await login_as(await make_user(UserRole.ADMIN))),
        "student": _token(world.students[0]),
    }
    async with ws_client() as c:
        with pytest.raises(WebSocketDisconnect) as exc:
            async with connect(f"/ws/sessions/{s['id']}?token={tokens[who]}", c) as ws:
                await ws.receive_json()
    assert (exc.value.code, exc.value.reason) == expected

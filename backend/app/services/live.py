"""Yoklama oturumlarının canlı yayını (WebSocket, FR-53).

Bağlantılar süreç belleğinde tutulur: tek API süreci için yeterlidir. Birden fazla worker
çalıştırılırsa yayın Redis pub/sub gibi paylaşılan bir kanala taşınmalıdır.
"""

import asyncio
import contextlib
from collections import defaultdict
from typing import Any

from fastapi import WebSocket


class SessionHub:
    def __init__(self) -> None:
        self._sockets: dict[int, set[WebSocket]] = defaultdict(set)

    def connect(self, session_id: int, ws: WebSocket) -> None:
        self._sockets[session_id].add(ws)

    def disconnect(self, session_id: int, ws: WebSocket) -> None:
        sockets = self._sockets.get(session_id)
        if sockets is not None:
            sockets.discard(ws)
            if not sockets:
                del self._sockets[session_id]

    def listeners(self, session_id: int) -> int:
        return len(self._sockets.get(session_id, ()))

    async def broadcast(self, session_id: int, message: dict[str, Any]) -> None:
        sockets = list(self._sockets.get(session_id, ()))
        if not sockets:
            return
        results = await asyncio.gather(
            *(ws.send_json(message) for ws in sockets), return_exceptions=True
        )
        for ws, result in zip(sockets, results, strict=True):
            if isinstance(result, Exception):  # kopmuş bağlantı
                self.disconnect(session_id, ws)
                with contextlib.suppress(Exception):
                    await ws.close()


hub = SessionHub()

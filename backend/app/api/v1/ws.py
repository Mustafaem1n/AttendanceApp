import contextlib
from datetime import datetime
from typing import Annotated

from fastapi import APIRouter, Depends, WebSocket, WebSocketDisconnect, status
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.clock import utcnow
from app.core.errors import AppError, unauthorized
from app.db.session import get_session_factory
from app.models import UserRole
from app.services import attendance
from app.services.auth import authenticate_access
from app.services.live import hub

router = APIRouter()


@router.websocket("/ws/sessions/{session_id}")
async def session_feed(
    ws: WebSocket,
    session_id: int,
    factory: Annotated[async_sessionmaker[AsyncSession], Depends(get_session_factory)],
    now: Annotated[datetime, Depends(utcnow)],
    token: str = "",
) -> None:
    """Öğretmenin QR ekranı için canlı sayaç + katılımcı akışı.

    Tarayıcılar WebSocket'e header ekleyemediği için access token `?token=` ile gelir.
    İlk mesaj `snapshot`; sonra `scan` ve `closed` olayları.
    """
    try:
        if not token:
            raise unauthorized()
        async with factory() as db:
            user, _ = await authenticate_access(db, token, None)
            if user.role not in (UserRole.ADMIN, UserRole.SUPER_ADMIN):
                raise AppError(403, "FORBIDDEN")
            session = await attendance.own_session(db, user, session_id)
            snapshot = await attendance.detail(db, session, now)
    except AppError as exc:
        code = {401: 4401, 403: 4403, 404: 4404}.get(
            exc.status_code, status.WS_1008_POLICY_VIOLATION
        )
        await ws.close(code=code, reason=exc.code)
        return

    await ws.accept()
    hub.connect(session_id, ws)
    try:
        await ws.send_json(
            {"type": "snapshot", **snapshot.model_dump(mode="json", exclude={"session_secret"})}
        )
        while True:  # istemci yalnızca bağlantıyı açık tutar
            await ws.receive_text()
    except WebSocketDisconnect:
        pass
    finally:
        hub.disconnect(session_id, ws)
        with contextlib.suppress(RuntimeError):
            await ws.close()

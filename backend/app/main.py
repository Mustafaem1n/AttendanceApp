import asyncio
import contextlib
import logging
from collections.abc import AsyncIterator

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.v1.router import api_router
from app.core.clock import utcnow
from app.core.config import get_settings
from app.core.errors import register_error_handlers
from app.db.session import SessionLocal
from app.services import notify
from app.services.attendance import close_expired

log = logging.getLogger(__name__)


async def _sweep_expired_sessions(interval: float) -> None:
    """Süresi dolan yoklamaları kapatır ve "Gelmedi"leri yazar (§5.3)."""
    while True:
        try:
            closed = await close_expired(SessionLocal, utcnow())
            if closed:
                log.info("%d yoklama oturumu süresi dolduğu için kapatıldı", closed)
        except Exception:
            log.exception("Oturum kapatma görevi başarısız")
        await asyncio.sleep(interval)


@contextlib.asynccontextmanager
async def lifespan(_: FastAPI) -> AsyncIterator[None]:
    task = asyncio.create_task(_sweep_expired_sessions(get_settings().session_sweep_seconds))
    yield
    task.cancel()
    with contextlib.suppress(asyncio.CancelledError):
        await task
    await notify.drain()  # kuyruktaki push bildirimleri gönderilsin


def create_app() -> FastAPI:
    settings = get_settings()
    # Üretimde API şeması/dokümanı dışarıya açılmaz.
    docs = settings.environment != "production"
    app = FastAPI(
        title=settings.app_name,
        version="0.1.0",
        lifespan=lifespan,
        docs_url="/docs" if docs else None,
        redoc_url=None,
        openapi_url="/openapi.json" if docs else None,
    )
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    register_error_handlers(app)
    app.include_router(api_router, prefix=settings.api_v1_prefix)
    return app


app = create_app()

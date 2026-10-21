"""Test veritabanı.

`TEST_DATABASE_URL` verilirse o kullanılır (CI). Verilmezse PATH'teki `initdb`/`pg_ctl` ile
geçici bir PostgreSQL kümesi açılır ve testler bitince silinir.
"""

import os
import shutil
import socket
import subprocess
import tempfile
from collections.abc import AsyncIterator, Callable, Coroutine, Iterator
from pathlib import Path
from typing import Any

import pytest
from alembic.config import Config
from httpx import ASGITransport, AsyncClient
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncEngine, async_sessionmaker, create_async_engine

from alembic import command
from app.core.config import get_settings
from app.core.rate_limit import limiter
from app.db.session import get_session_factory
from app.main import app
from app.models import Base, UserRole
from app.services import notify
from app.services.users import create_user

pytest_plugins = ["tests.fixtures_attendance"]

BACKEND_DIR = Path(__file__).resolve().parents[1]
PASSWORD = "dogru-sifre-123"


def _free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


def _run(*args: str, check: bool = True) -> None:
    subprocess.run(args, check=check, capture_output=True)


@pytest.fixture(scope="session")
def database_url() -> Iterator[str]:
    if url := os.environ.get("TEST_DATABASE_URL"):
        yield url
        return
    if not shutil.which("initdb"):
        pytest.skip("PostgreSQL bulunamadı: TEST_DATABASE_URL ayarlayın veya PostgreSQL kurun")

    data_dir = Path(tempfile.mkdtemp(prefix="yoklama-pg-"))
    port = str(_free_port())
    options = f"-p {port} -c listen_addresses=127.0.0.1 -c unix_socket_directories='' -F"
    _run("initdb", "-D", str(data_dir), "-U", "test", "--auth=trust", "-E", "UTF8")
    _run("pg_ctl", "-D", str(data_dir), "-o", options, "-w", "-l", str(data_dir / "log"), "start")
    try:
        _run("createdb", "-h", "127.0.0.1", "-p", port, "-U", "test", "yoklama_test")
        yield f"postgresql+asyncpg://test@127.0.0.1:{port}/yoklama_test"
    finally:
        _run("pg_ctl", "-D", str(data_dir), "-m", "immediate", "stop", check=False)
        shutil.rmtree(data_dir, ignore_errors=True)


@pytest.fixture(scope="session")
def migrated(database_url: str) -> str:
    """Şema `create_all` ile değil, gerçek migration'larla kurulur."""
    os.environ["DATABASE_URL"] = database_url
    get_settings.cache_clear()
    command.upgrade(Config(str(BACKEND_DIR / "alembic.ini")), "head")
    return database_url


@pytest.fixture(scope="session")
async def engine(migrated: str) -> AsyncIterator[AsyncEngine]:
    eng = create_async_engine(migrated)
    yield eng
    await eng.dispose()


@pytest.fixture
async def sessionmaker(engine: AsyncEngine) -> AsyncIterator[async_sessionmaker[Any]]:
    yield async_sessionmaker(engine, expire_on_commit=False)
    await notify.drain()  # arka planda bildirim yazan görevler tabloları kilitlemesin
    async with engine.begin() as conn:
        await conn.execute(
            text(f"TRUNCATE {', '.join(Base.metadata.tables)} RESTART IDENTITY CASCADE")
        )


@pytest.fixture
async def client(sessionmaker: async_sessionmaker[Any]) -> AsyncIterator[AsyncClient]:
    # Her istek kendi oturumunu alır → eşzamanlı istekler gerçekten yarışır.
    app.dependency_overrides[get_session_factory] = lambda: sessionmaker
    limiter.reset()
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test/api/v1") as c:
        yield c
    app.dependency_overrides.clear()


MakeUser = Callable[..., Coroutine[Any, Any, Any]]


@pytest.fixture
def make_user(sessionmaker: async_sessionmaker[Any]) -> MakeUser:
    counter = iter(range(1, 10_000))

    async def _make(role: UserRole = UserRole.STUDENT, **kwargs: Any) -> Any:
        n = next(counter)
        data: dict[str, Any] = {
            "first_name": "Ad",
            "last_name": f"Soyad{n}",
            "email": f"user{n}@uni.edu.tr",
            "password": PASSWORD,
            "student_no": f"2026{n:04d}" if role is UserRole.STUDENT else None,
        }
        data.update(kwargs)
        async with sessionmaker() as db:
            return await create_user(db, role=role, **data)

    return _make


Headers = dict[str, str]
LoginAs = Callable[[Any], Coroutine[Any, Any, Headers]]


@pytest.fixture
def login_as(client: AsyncClient) -> LoginAs:
    """Kullanıcı adına giriş yapıp korumalı istekler için header döner."""

    async def _login(user: Any) -> Headers:
        install_id = f"install-user-{user.id:04d}"
        platform = "android" if user.role is UserRole.STUDENT else "web"
        r = await client.post(
            "/auth/login",
            json={
                "identifier": user.email,
                "password": PASSWORD,
                "install_id": install_id,
                "platform": platform,
            },
        )
        assert r.status_code == 200, r.text
        return {"Authorization": f"Bearer {r.json()['access_token']}", "X-Install-Id": install_id}

    return _login


@pytest.fixture
async def active_term(client: AsyncClient, make_user: MakeUser, login_as: LoginAs) -> Any:
    sa = await make_user(UserRole.SUPER_ADMIN)
    r = await client.post(
        "/admin/terms",
        json={
            "name": "2026-2027 Güz",
            "start_date": "2026-09-21",
            "end_date": "2027-01-15",
            "is_active": True,
        },
        headers=await login_as(sa),
    )
    assert r.status_code == 201, r.text
    return r.json()

import os
import subprocess
import sys
from pathlib import Path

from httpx import AsyncClient

from tests.conftest import BACKEND_DIR


def _cli(*args: str, password: str, database_url: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, "-m", "app.cli", *args],
        input=password + "\n",
        text=True,
        capture_output=True,
        cwd=Path(BACKEND_DIR),
        env={**os.environ, "DATABASE_URL": database_url},
        check=False,
    )


async def test_create_superadmin(client: AsyncClient, migrated: str) -> None:
    args = (
        "create-superadmin",
        "--email",
        "Root@Uni.edu.tr",
        "--first-name",
        "Sis",
        "--last-name",
        "Yönetici",
    )
    r = _cli(*args, password="super-gizli-1", database_url=migrated)
    assert r.returncode == 0, r.stderr
    assert "root@uni.edu.tr" in r.stdout

    r = _cli(*args, password="super-gizli-1", database_url=migrated)
    assert r.returncode != 0
    assert "EMAIL_TAKEN" in r.stderr

    login = await client.post(
        "/auth/login",
        json={
            "identifier": "root@uni.edu.tr",
            "password": "super-gizli-1",
            "install_id": "install-cli-0001",
            "platform": "web",
        },
    )
    assert login.json()["user"]["role"] == "super_admin"

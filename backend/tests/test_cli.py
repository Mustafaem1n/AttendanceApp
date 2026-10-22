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


async def test_seed_demo(client: AsyncClient, migrated: str) -> None:
    r = _cli("seed-demo", "--students", "3", password="", database_url=migrated)
    assert r.returncode == 0, r.stderr
    assert "ogretmen@demo.edu.tr" in r.stdout
    # Tekrar çalıştırmak çoğaltmaz, eksik öğrencileri ekler
    r = _cli("seed-demo", "--students", "4", password="", database_url=migrated)
    assert r.returncode == 0, r.stderr

    teacher = await client.post(
        "/auth/login",
        json={
            "identifier": "ogretmen@demo.edu.tr",
            "password": "demo1234",
            "install_id": "install-demo-0001",
            "platform": "web",
        },
    )
    headers = {"Authorization": f"Bearer {teacher.json()['access_token']}"}
    courses = (await client.get("/admin/courses", headers=headers)).json()
    assert [(c["code"], c["sections"][0]["student_count"]) for c in courses] == [("DEMO101", 4)]

    student = await client.post(
        "/auth/login",
        json={
            "identifier": "DEMO0004",
            "password": "demo1234",
            "install_id": "install-demo-0002",
            "platform": "android",
        },
    )
    assert student.status_code == 200, student.text


def test_seed_demo_refuses_production(migrated: str) -> None:
    r = subprocess.run(
        [sys.executable, "-m", "app.cli", "seed-demo"],
        text=True,
        capture_output=True,
        cwd=Path(BACKEND_DIR),
        env={
            **os.environ,
            "DATABASE_URL": migrated,
            "ENVIRONMENT": "production",
            "JWT_SECRET": "x" * 40,
        },
        check=False,
    )
    assert r.returncode != 0
    assert "Üretim" in r.stderr

"""Yönetim komutları.

    uv run python -m app.cli create-superadmin --email admin@uni.edu.tr \
        --first-name Ad --last-name Soyad

Şifre etkileşimli sorulur; betiklerde stdin'den okunur (`echo "$PASS" | ...`).
"""

import argparse
import asyncio
import getpass
import sys

from app.core.errors import AppError
from app.db.session import SessionLocal, engine
from app.models import UserRole
from app.schemas.auth import CreateTeacherRequest
from app.services.users import create_user


def _read_password() -> str:
    if not sys.stdin.isatty():
        return sys.stdin.readline().rstrip("\n")
    password = getpass.getpass("Şifre: ")
    if password != getpass.getpass("Şifre (tekrar): "):
        sys.exit("Şifreler eşleşmiyor.")
    return password


async def _create_superadmin(args: argparse.Namespace) -> None:
    # Doğrulama kuralları öğretmen oluşturmayla aynı (e-posta biçimi, şifre ≥ 8).
    body = CreateTeacherRequest(
        first_name=args.first_name,
        last_name=args.last_name,
        email=args.email,
        password=_read_password(),
    )
    try:
        async with SessionLocal() as db:
            user = await create_user(db, role=UserRole.SUPER_ADMIN, **body.model_dump())
    except AppError as exc:
        sys.exit(f"Hata: {exc.code}")
    finally:
        await engine.dispose()
    print(f"Super admin oluşturuldu: {user.email} (id={user.id})")


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(prog="python -m app.cli")
    sub = parser.add_subparsers(dest="command", required=True)

    p = sub.add_parser("create-superadmin", help="Super admin hesabı oluştur")
    p.add_argument("--email", required=True)
    p.add_argument("--first-name", required=True)
    p.add_argument("--last-name", required=True)

    args = parser.parse_args(argv)
    if args.command == "create-superadmin":
        asyncio.run(_create_superadmin(args))


if __name__ == "__main__":
    main()

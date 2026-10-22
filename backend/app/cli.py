"""Yönetim komutları.

    uv run python -m app.cli create-superadmin --email admin@uni.edu.tr \
        --first-name Ad --last-name Soyad
    uv run python -m app.cli seed-demo --students 30

Şifre etkileşimli sorulur; betiklerde stdin'den okunur (`echo "$PASS" | ...`).
"""

import argparse
import asyncio
import getpass
import sys
from datetime import date, time, timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.errors import AppError
from app.core.security import hash_password
from app.db.session import SessionLocal, engine
from app.models import Course, Enrollment, User, UserRole
from app.schemas.auth import CreateTeacherRequest
from app.schemas.courses import CourseCreate, SectionIn, SlotIn, TermCreate
from app.services import courses, terms
from app.services.users import create_user

DEMO_DOMAIN = "demo.edu.tr"
DEMO_TEACHER = f"ogretmen@{DEMO_DOMAIN}"
DEMO_COURSE = "DEMO101"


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


def demo_student_email(n: int) -> str:
    return f"ogrenci{n:03d}@{DEMO_DOMAIN}"


async def _get_or_create_user(
    db: AsyncSession, password_hash: str, role: UserRole, email: str, **fields: str | None
) -> User:
    user = await db.scalar(select(User).where(User.email == email))
    if user is None:
        user = User(role=role, email=email, password_hash=password_hash, **fields)
        db.add(user)
        await db.flush()
    return user


async def seed_demo(db: AsyncSession, students: int, password: str) -> dict[str, object]:
    """Demo öğretmen + her gün açık DEMO101 dersi + kayıtlı öğrenciler. Tekrar çalıştırılabilir:
    var olanlar korunur, eksikler eklenir."""
    term = await terms.get_active_term(db)
    if term is None:
        today = date.today()
        term = await terms.create_term(
            db,
            TermCreate(
                name=f"Demo dönemi {today.year}",
                start_date=today - timedelta(days=30),
                end_date=today + timedelta(days=120),
                is_active=True,
            ),
        )

    password_hash = await hash_password(password)  # tüm demo hesapları aynı şifre: bir kez hesapla
    teacher = await _get_or_create_user(
        db, password_hash, UserRole.ADMIN, DEMO_TEACHER, first_name="Demo", last_name="Öğretmen"
    )
    await db.commit()

    course = await db.scalar(
        select(Course).where(
            Course.term_id == term.id, Course.teacher_id == teacher.id, Course.code == DEMO_COURSE
        )
    )
    if course is None:
        # Haftanın her günü 08:00-22:00: "Yoklama Al" demo sırasında şubeyi her zaman bulur.
        slots = [SlotIn(weekday=d, start_time=time(8), end_time=time(22)) for d in range(7)]
        out = await courses.create_course(
            db,
            teacher,
            CourseCreate(
                code=DEMO_COURSE,
                name="Demo Dersi",
                absence_limit=4,
                section=SectionIn(name="1", classroom="A-101", slots=slots),
            ),
        )
        course_id, section_id = out.id, out.sections[0].id
    else:
        course_id = course.id
        section_id = (await courses.get_course(db, teacher, course.id)).sections[0].id

    enrolled = set(
        await db.scalars(
            select(Enrollment.student_id).where(
                Enrollment.course_id == course_id, Enrollment.left_at.is_(None)
            )
        )
    )
    for n in range(1, students + 1):
        student = await _get_or_create_user(
            db,
            password_hash,
            UserRole.STUDENT,
            demo_student_email(n),
            first_name="Öğrenci",
            last_name=f"{n:03d}",
            student_no=f"DEMO{n:04d}",
        )
        if student.id not in enrolled:
            db.add(Enrollment(student_id=student.id, section_id=section_id, course_id=course_id))
    await db.commit()
    return {"term": term.name, "course_id": course_id, "section_id": section_id}


async def _seed_demo(args: argparse.Namespace) -> None:
    if get_settings().environment == "production" and not args.force:
        sys.exit("Üretim ortamında demo verisi oluşturulmaz (gerekirse --force).")
    try:
        async with SessionLocal() as db:
            result = await seed_demo(db, args.students, args.password)
    except AppError as exc:
        sys.exit(f"Hata: {exc.code}")
    finally:
        await engine.dispose()
    print(f"Demo verisi hazır ({result['term']}, {DEMO_COURSE}).")
    print(f"  Öğretmen : {DEMO_TEACHER}")
    last = demo_student_email(args.students) if args.students else "-"
    print(f"  Öğrenci  : {demo_student_email(1)} … {last}  (veya öğrenci no DEMO0001 …)")
    print(f"  Şifre    : {args.password}")


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(prog="python -m app.cli")
    sub = parser.add_subparsers(dest="command", required=True)

    p = sub.add_parser("create-superadmin", help="Super admin hesabı oluştur")
    p.add_argument("--email", required=True)
    p.add_argument("--first-name", required=True)
    p.add_argument("--last-name", required=True)

    p = sub.add_parser("seed-demo", help="Demo öğretmen, ders ve öğrenciler oluştur")
    p.add_argument("--students", type=int, default=30)
    p.add_argument("--password", default="demo1234")
    p.add_argument("--force", action="store_true", help="Üretim ortamında da çalıştır")

    args = parser.parse_args(argv)
    if args.command == "create-superadmin":
        asyncio.run(_create_superadmin(args))
    elif args.command == "seed-demo":
        asyncio.run(_seed_demo(args))


if __name__ == "__main__":
    main()

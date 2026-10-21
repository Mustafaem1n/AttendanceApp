import csv
import io
from datetime import timedelta
from typing import Any

from httpx import AsyncClient
from openpyxl import load_workbook

from app.models import UserRole
from tests.conftest import LoginAs, MakeUser
from tests.fixtures_attendance import World
from tests.test_courses import code, course_body, slot

# Fixture saati: 20 Ekim 2026 Salı 09:50 (İstanbul); oturumlar haftada bir
DAYS = ["20.10.2026", "27.10.2026", "03.11.2026"]


async def _sessions(
    world: World, attendance: list[list[int]], section_id: int | None = None
) -> None:
    for scanners in attendance:
        s = await world.start(section_id=section_id)
        for i in scanners:
            assert (await world.scan(world.students[i], world.qr(s))).status_code == 200
        await world.client.post(f"/admin/sessions/{s['id']}/close", headers=world.teacher)
        world.clock.advance(days=7)


async def _export(
    world: World, fmt: str = "csv", headers: dict[str, str] | None = None, **params: Any
) -> Any:
    query = {"course_id": world.course["id"], "format": fmt, **params}
    return await world.client.get("/admin/export", params=query, headers=headers or world.teacher)


def _rows(r: Any) -> list[list[str]]:
    assert r.content.startswith(b"\xef\xbb\xbf")  # UTF-8 BOM (FR-94)
    return list(csv.reader(io.StringIO(r.content.decode("utf-8-sig")), delimiter=";"))


async def test_csv_matrix(world: World, make_user: MakeUser, login_as: LoginAs) -> None:
    # Türkçe karakterli öğrenci
    turkish = await make_user(first_name="Çağrı", last_name="Şükrüoğlu", student_no="2026ÇĞ")
    h = await login_as(turkish)
    await world.client.post("/enrollments", json={"section_id": world.section_id}, headers=h)
    world.students.append(h)

    # 3 oturum: öğrenci 0 hep, 1 bir kez, 2 hiç, 3 (Çağrı) ikinci ve üçüncü
    await _sessions(world, [[0, 1], [0, 3], [0, 3]])
    r = await _export(world)
    assert r.status_code == 200
    assert r.headers["content-type"].startswith("text/csv")
    assert "filename*=UTF-8''MAT101.csv" in r.headers["content-disposition"]

    header, *rows = _rows(r)
    assert header == ["Öğrenci No", "Ad Soyad", "Şube", *DAYS, "Geldi", "Gelmedi", "Devamsızlık %"]
    by_name = {row[1]: row[2:] for row in rows}
    assert by_name["Çağrı Şükrüoğlu"] == ["1", "-", "+", "+", "2", "1", "33"]
    values = sorted(v for k, v in by_name.items() if k != "Çağrı Şükrüoğlu")
    assert values == sorted(
        [
            ["1", "+", "+", "+", "3", "0", "0"],
            ["1", "+", "-", "-", "1", "2", "67"],
            ["1", "-", "-", "-", "0", "3", "100"],
        ]
    )


async def test_course_vs_section_scope(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    """Ders bazında tüm şubeler; diğer şubenin oturumunda hücre boş kalır."""
    other_section = world.course["sections"][1]["id"]
    h = await login_as(await make_user())
    await world.client.post("/enrollments", json={"section_id": other_section}, headers=h)
    world.students.append(h)

    await _sessions(world, [[0]])  # Şube 1, 20.10
    world.clock.now -= timedelta(days=6)  # Çarşamba 21.10, şube 2
    await _sessions(world, [[3]], section_id=other_section)

    header, *rows = _rows(await _export(world))
    assert header[3:5] == ["20.10.2026", "21.10.2026"]
    by_section = sorted((row[2], row[3:5]) for row in rows)
    assert by_section == [("1", ["+", ""]), ("1", ["-", ""]), ("1", ["-", ""]), ("2", ["", "+"])]

    header, *rows = _rows(await _export(world, section_id=world.section_id))
    assert header[3:4] == ["20.10.2026"] and len(header) == 7
    assert {row[2] for row in rows} == {"1"}
    r = await _export(world, fmt="xlsx", section_id=world.section_id)
    assert "MAT101_Sube_1.xlsx" in r.headers["content-disposition"]
    assert "UTF-8''MAT101_%C5%9Eube_1.xlsx" in r.headers["content-disposition"]


async def test_date_range_and_empty_range(world: World) -> None:
    await _sessions(world, [[0], [0], [0]])
    header, *_ = _rows(await _export(world, date_from="2026-10-27", date_to="2026-11-03"))
    assert header[3:5] == DAYS[1:]

    # Oturum olmayan aralık: tarih sütunu yok, öğrenciler sıfırla listelenir
    header, *rows = _rows(await _export(world, date_from="2026-12-01", date_to="2026-12-31"))
    assert header == ["Öğrenci No", "Ad Soyad", "Şube", "Geldi", "Gelmedi", "Devamsızlık %"]
    assert [row[3:] for row in rows] == [["0", "0", "0"]] * 3


async def test_open_sessions_and_same_day(world: World) -> None:
    await _sessions(world, [[0]])
    world.clock.now -= timedelta(days=7) - timedelta(hours=2)  # aynı gün 11:50
    await _sessions(world, [[1]])
    await world.start()  # açık oturum dışa aktarılmaz
    header, *_ = _rows(await _export(world))
    assert header[3:5] == ["20.10.2026 09:50", "20.10.2026 11:50"]
    assert len(header) == 8


async def test_sectionless_course(
    client: AsyncClient, make_user: MakeUser, login_as: LoginAs, active_term: Any
) -> None:
    t = await login_as(await make_user(UserRole.ADMIN))
    course = (
        await client.post(
            "/admin/courses",
            json=course_body(code="FIZ101", section=None, slots=[slot(3, "13:00", "15:00")]),
            headers=t,
        )
    ).json()
    s = await login_as(await make_user())
    await client.post("/enrollments", json={"section_id": course["sections"][0]["id"]}, headers=s)
    r = await client.get(
        "/admin/export", params={"course_id": course["id"], "format": "csv"}, headers=t
    )
    _, row = _rows(r)
    assert row[2] == ""  # şubesiz
    assert "FIZ101.csv" in r.headers["content-disposition"]


async def test_xlsx_formatting_and_formula_injection(
    world: World, make_user: MakeUser, login_as: LoginAs
) -> None:
    evil = await make_user(first_name='=HYPERLINK("http://x")', last_name="Kötü")
    h = await login_as(evil)
    await world.client.post("/enrollments", json={"section_id": world.section_id}, headers=h)
    world.students.append(h)
    await _sessions(world, [[0, 3]])

    r = await _export(world, fmt="xlsx")
    assert r.headers["content-type"].startswith(
        "application/vnd.openxmlformats-officedocument.spreadsheetml"
    )
    ws = load_workbook(io.BytesIO(r.content)).active
    assert ws is not None
    assert ws.title == "MAT101"
    assert ws.freeze_panes == "D2"
    assert ws["A1"].value == "Öğrenci No" and ws["A1"].font.bold
    assert ws["A1"].fill.fgColor.rgb.endswith("283593")

    fills = {
        ws.cell(row=i, column=4).value: ws.cell(row=i, column=4).fill.fgColor.rgb[-6:]
        for i in range(2, ws.max_row + 1)
    }
    assert fills == {"+": "C8E6C9", "-": "FFCDD2"}

    evil_cell = next(
        ws.cell(row=i, column=2)
        for i in range(2, ws.max_row + 1)
        if str(ws.cell(row=i, column=2).value).startswith("=HYPERLINK")
    )
    assert evil_cell.data_type == "s"  # formül değil, metin

    # CSV'de ' önekiyle metin olarak kalır
    rows = _rows(await _export(world))
    assert any(row[1] == '\'=HYPERLINK("http://x") Kötü' for row in rows)


async def test_export_errors(world: World, make_user: MakeUser, login_as: LoginAs) -> None:
    other = await login_as(await make_user(UserRole.ADMIN))
    assert (await _export(world, headers=other)).status_code == 404
    assert (await _export(world, headers=world.students[0])).status_code == 403

    foreign = (
        await world.client.post(
            "/admin/courses",
            json=course_body(code="KIM101", slots=[slot(4, "09:00", "10:00")]),
            headers=other,
        )
    ).json()
    r = await _export(world, section_id=foreign["sections"][0]["id"])
    assert r.status_code == 404

    r = await _export(world, date_from="2026-11-01", date_to="2026-10-01")
    assert (r.status_code, code(r)) == (422, "INVALID_DATE_RANGE")
    r = await _export(world, fmt="pdf")
    assert code(r) == "VALIDATION_ERROR"

import pytest

from app.core.errors import AppError
from app.services import qr_token

SECRET = bytes(range(32))


def code_of(fn: object, *args: object) -> str | None:
    try:
        fn(*args)  # type: ignore[operator]
    except AppError as exc:
        return exc.code
    return None


def test_known_vector() -> None:
    """Flutter'daki qr_token_test.dart aynı vektörü kullanır: iki taraf aynı QR'ı üretmeli."""
    assert qr_token.build(SECRET, 42, 1700000005.5) == "YKL1|42|340000001|FUeTpMnU82vVBmyzW7CSBw"
    assert qr_token.sign(SECRET, 7, 0) == "qUQWY8OgXf3Gp6x0Go9giw"


@pytest.mark.parametrize(
    ("scan_at", "expected"),
    [
        (1000.0, None),  # periyodun başı (5 sn'lik periyot)
        (1004.99, None),  # periyodun sonu
        (1005.99, None),  # yeni periyodun ilk 1 sn'si: tolerans
        (1006.0, "QR_EXPIRED"),  # tolerans bitti
        (1012.0, "QR_EXPIRED"),  # iki periyot eski
        (999.0, "QR_EXPIRED"),  # gelecekteki periyot
    ],
)
def test_period_and_tolerance(scan_at: float, expected: str | None) -> None:
    payload = qr_token.parse(qr_token.build(SECRET, 5, 1000.0))
    assert code_of(qr_token.verify, SECRET, payload, scan_at) == expected


@pytest.mark.parametrize(
    "raw",
    [
        "",
        "merhaba",
        "YKL1|5|100",
        "YKL2|5|100|abc",
        "YKL1|x|100|abc",
        "YKL1|5|-1|abc",
        "YKL1|0|100|abc",
        "YKL1|5|100|",
    ],
)
def test_malformed(raw: str) -> None:
    assert code_of(qr_token.parse, raw) == "QR_INVALID"


def test_tampered_signature_and_wrong_secret() -> None:
    raw = qr_token.build(SECRET, 5, 1000.0)
    payload = qr_token.parse(raw)
    other_period = qr_token.QrPayload(5, payload.period + 1, payload.signature)
    other_session = qr_token.QrPayload(6, payload.period, payload.signature)
    assert code_of(qr_token.verify, SECRET, other_period, 1010.0) == "QR_INVALID"
    assert code_of(qr_token.verify, SECRET, other_session, 1000.0) == "QR_INVALID"
    assert code_of(qr_token.verify, b"x" * 32, payload, 1000.0) == "QR_INVALID"

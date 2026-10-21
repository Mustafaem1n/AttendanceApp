from datetime import UTC, datetime


def utcnow() -> datetime:
    """Testlerde `app.dependency_overrides[utcnow]` ile sabitlenebilir."""
    return datetime.now(UTC)

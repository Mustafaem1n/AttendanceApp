"""Sorgu yardımcıları."""

LIKE_ESCAPE = "\\"


def contains_pattern(text: str) -> str:
    """ILIKE için "içerir" deseni; aranan metindeki % ve _ jokerleri düz karakter sayılır.
    `ilike(pattern, escape=LIKE_ESCAPE)` ile kullanılır."""
    escaped = text.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
    return f"%{escaped}%"

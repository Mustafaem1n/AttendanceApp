from datetime import datetime

from pydantic import BaseModel


class InboxItem(BaseModel):
    """Uygulama içi bildirim kutusundaki bir bildirim (kullanıcının dilinde)."""

    id: int
    type: str
    title: str
    body: str
    data: dict[str, str]  # dokununca gidilecek ekran için (push ile aynı)
    created_at: datetime

"""Push bildirimleri (PLAN.md §3.11, FR-55, FR-82, FR-14, FR-17).

İstek akışını yavaşlatmamak için gönderim arka planda, ayrı bir veritabanı oturumuyla yapılır.
Firebase yapılandırılmamışsa (FIREBASE_CREDENTIALS boş) bildirimler kaydedilir ama gönderilmez.
"""

import asyncio
import logging
from collections.abc import Iterable, Sequence
from dataclasses import dataclass, field
from enum import StrEnum
from typing import Any, Protocol

from sqlalchemy import delete, func, select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.config import get_settings
from app.models import NotificationLog, NotificationStatus, PushToken
from app.schemas.notifications import InboxItem

log = logging.getLogger(__name__)


class Kind(StrEnum):
    SESSION_STARTED = "session_started"
    ABSENCE_ONE_LEFT = "absence_one_left"
    ABSENCE_EXCEEDED = "absence_exceeded"
    DEVICE_REQUEST = "device_request"
    DEVICE_REQUEST_APPROVED = "device_request_approved"
    DEVICE_REQUEST_REJECTED = "device_request_rejected"


# (başlık, metin) — {course}, {name} parametreleri
TEXTS: dict[Kind, dict[str, tuple[str, str]]] = {
    Kind.SESSION_STARTED: {
        "tr": ("{course} yoklaması başladı", "QR kodu okutmak için dokun."),
        "en": ("{course} attendance started", "Tap to scan the QR code."),
    },
    Kind.ABSENCE_ONE_LEFT: {
        "tr": ("{course} devamsızlık uyarısı", "{course} devamsızlık sınırına 1 hakkın kaldı."),
        "en": ("{course} absence warning", "You have 1 absence left in {course}."),
    },
    Kind.ABSENCE_EXCEEDED: {
        "tr": ("{course} devamsızlık sınırı", "{course} devamsızlık sınırını aştın."),
        "en": ("{course} absence limit", "You have exceeded the absence limit in {course}."),
    },
    Kind.DEVICE_REQUEST: {
        "tr": ("Cihaz değişikliği talebi", "{name} cihaz değişikliği talep etti."),
        "en": ("Device change request", "{name} requested a device change."),
    },
    Kind.DEVICE_REQUEST_APPROVED: {
        "tr": ("Talebin onaylandı", "Cihaz değişikliği talebin onaylandı."),
        "en": ("Request approved", "Your device change request was approved."),
    },
    Kind.DEVICE_REQUEST_REJECTED: {
        "tr": ("Talebin reddedildi", "Cihaz değişikliği talebin reddedildi."),
        "en": ("Request rejected", "Your device change request was rejected."),
    },
}


@dataclass(frozen=True)
class Note:
    """Bir kullanıcıya gidecek bildirim. `tokens` verilirse kayıtlı token'lar yerine onlar
    kullanılır (ör. henüz giriş yapamamış yeni cihazın talepte gönderdiği token)."""

    user_id: int
    kind: Kind
    params: dict[str, str] = field(default_factory=dict)
    data: dict[str, str] = field(default_factory=dict)
    tokens: tuple[str, ...] | None = None


@dataclass(frozen=True)
class Message:
    token: str
    title: str
    body: str
    data: dict[str, str]


INVALID = "invalid"  # token artık geçersiz → silinir


class Sender(Protocol):
    def send(self, messages: Sequence[Message]) -> list[str | None]:
        """Her mesaj için None (gönderildi), INVALID veya başka bir hata kodu döner."""
        ...


class FirebaseSender:
    def __init__(self, credentials_path: str) -> None:
        import firebase_admin
        from firebase_admin import credentials

        self._app = firebase_admin.initialize_app(
            credentials.Certificate(credentials_path), name="yoklama"
        )

    def send(self, messages: Sequence[Message]) -> list[str | None]:
        from firebase_admin import messaging

        fcm = [
            messaging.Message(
                fid=m.token,  # istemcinin onRegistered ile bildirdiği Firebase kurulum kimliği
                notification=messaging.Notification(title=m.title, body=m.body),
                data={**m.data, "title": m.title, "body": m.body},
                android=messaging.AndroidConfig(priority="high"),
                apns=messaging.APNSConfig(
                    payload=messaging.APNSPayload(aps=messaging.Aps(sound="default"))
                ),
            )
            for m in messages
        ]
        result: list[str | None] = []
        for i in range(0, len(fcm), 500):  # FCM toplu gönderim sınırı
            batch = messaging.send_each(fcm[i : i + 500], app=self._app)
            for r in batch.responses:
                if r.success:
                    result.append(None)
                elif isinstance(
                    r.exception, messaging.UnregisteredError | messaging.SenderIdMismatchError
                ):
                    result.append(INVALID)
                else:
                    result.append("error")
        return result


_sender: Sender | None = None
_configured = False
_tasks: set[asyncio.Task[None]] = set()


def get_sender() -> Sender | None:
    global _sender, _configured
    if not _configured:
        _configured = True
        path = get_settings().firebase_credentials
        if path:
            try:
                _sender = FirebaseSender(path)
            except Exception:
                log.exception("Firebase başlatılamadı; push bildirimleri kapalı")
    return _sender


def set_sender(sender: Sender | None) -> None:
    """Testler için."""
    global _sender, _configured
    _sender, _configured = sender, True


def render(kind: Kind, locale: str, params: dict[str, str]) -> tuple[str, str]:
    title, body = TEXTS[kind].get(locale, TEXTS[kind]["tr"])
    return title.format(**params), body.format(**params)


def enqueue(db: AsyncSession, notes: Iterable[Note]) -> None:
    """Bildirimleri arka planda gönderir; çağıranın transaction'ı commit edilmiş olmalı."""
    batch = list(notes)
    if not batch:
        return
    factory = async_sessionmaker(db.bind, expire_on_commit=False)
    task = asyncio.create_task(_deliver(factory, batch))
    _tasks.add(task)
    task.add_done_callback(_tasks.discard)


async def drain() -> None:
    """Bekleyen gönderimlerin bitmesini bekler (testler ve kapanış için)."""
    while _tasks:
        await asyncio.gather(*list(_tasks), return_exceptions=True)


async def _deliver(factory: async_sessionmaker[AsyncSession], notes: list[Note]) -> None:
    try:
        async with factory() as db:
            await _deliver_in(db, notes)
            await db.commit()
    except Exception:
        log.exception("Bildirim gönderilemedi")


async def _deliver_in(db: AsyncSession, notes: list[Note]) -> None:
    user_ids = {n.user_id for n in notes if n.tokens is None}
    rows = await db.scalars(select(PushToken).where(PushToken.user_id.in_(user_ids)))
    by_user: dict[int, list[PushToken]] = {}
    for t in rows:
        by_user.setdefault(t.user_id, []).append(t)

    messages: list[Message] = []
    owners: list[int] = []  # mesaj → not indeksi
    for i, note in enumerate(notes):
        targets: list[tuple[str, str]] = (
            [(tok, "tr") for tok in note.tokens]
            if note.tokens is not None
            else [(t.token, t.locale) for t in by_user.get(note.user_id, [])]
        )
        for token, locale in targets:
            title, body = render(note.kind, locale, note.params)
            messages.append(Message(token, title, body, {"type": note.kind.value, **note.data}))
            owners.append(i)

    sender = get_sender()
    if sender is None or not messages:
        # Firebase yapılandırılmamış ya da kimsenin token'ı yok: yalnızca kayıt
        for note in notes:
            _log(db, note, NotificationStatus.SKIPPED)
        return

    results = await asyncio.to_thread(sender.send, messages)
    invalid = [m.token for m, r in zip(messages, results, strict=True) if r == INVALID]
    if invalid:
        await db.execute(delete(PushToken).where(PushToken.token.in_(invalid)))

    delivered: dict[int, bool] = {}
    for owner, r in zip(owners, results, strict=True):
        delivered[owner] = delivered.get(owner, False) or r is None
    for i, note in enumerate(notes):
        if i not in delivered:
            status = NotificationStatus.SKIPPED  # bu kullanıcının token'ı yok
        else:
            status = NotificationStatus.SENT if delivered[i] else NotificationStatus.FAILED
        _log(db, note, status)


def _log(db: AsyncSession, note: Note, status: NotificationStatus) -> None:
    payload: dict[str, Any] = {"params": note.params, "data": note.data}
    db.add(
        NotificationLog(user_id=note.user_id, type=note.kind.value, payload=payload, status=status)
    )


async def register_token(
    db: AsyncSession,
    user_id: int,
    device_id: int | None,
    token: str,
    platform: str,
    locale: str,
) -> None:
    """Token'ı bu kullanıcıya bağlar; aynı token başka hesaptaysa devralır (cihaz el değiştirdi)."""
    from sqlalchemy.dialects.postgresql import insert

    values = {"user_id": user_id, "device_id": device_id, "platform": platform, "locale": locale}
    await db.execute(
        insert(PushToken)
        .values(token=token, **values)
        .on_conflict_do_update(
            index_elements=[PushToken.token], set_={**values, "updated_at": func.now()}
        )
    )
    await db.commit()


async def remove_token(db: AsyncSession, user_id: int, token: str) -> None:
    await db.execute(
        delete(PushToken).where(PushToken.token == token, PushToken.user_id == user_id)
    )


async def inbox(db: AsyncSession, user_id: int, locale: str, limit: int = 50) -> list[InboxItem]:
    """Kullanıcının bildirim geçmişi (yeni önce). Push gönderilmemiş (Firebase yok, token yok)
    bildirimler de listelenir: uygulama içi bildirim kutusu."""
    rows = await db.scalars(
        select(NotificationLog)
        .where(NotificationLog.user_id == user_id)
        .order_by(NotificationLog.sent_at.desc(), NotificationLog.id.desc())
        .limit(limit)
    )
    items = []
    for row in rows:
        try:
            kind = Kind(row.type)
        except ValueError:  # eski/bilinmeyen tür
            continue
        params = {k: str(v) for k, v in (row.payload.get("params") or {}).items()}
        data = {k: str(v) for k, v in (row.payload.get("data") or {}).items()}
        title, body = render(kind, locale, params)
        items.append(
            InboxItem(
                id=row.id,
                type=kind.value,
                title=title,
                body=body,
                data=data,
                created_at=row.sent_at,
            )
        )
    return items

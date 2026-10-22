"""Cihaz değişikliği talepleri (FR-14, FR-15, FR-16)."""

from collections.abc import Iterable
from datetime import UTC, datetime

from sqlalchemy import ColumnElement, SQLColumnExpression, delete, select, text, true
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import aliased

from app.core.config import get_settings
from app.core.errors import AppError, forbidden
from app.core.rate_limit import limiter
from app.core.security import (
    DEVICE_REQUEST_STATUS_LIFETIME,
    create_device_request_token,
    decode_token,
)
from app.models import (
    Course,
    Device,
    DeviceChangeRequest,
    DeviceRequestKind,
    DeviceRequestStatus,
    Enrollment,
    PushToken,
    Term,
    User,
    UserRole,
)
from app.schemas.auth import DeviceInfo
from app.schemas.devices import (
    AdminDeviceRequest,
    CreateDeviceRequest,
    DeviceSummary,
    MyDeviceRequest,
    MyDeviceRequestResponse,
    StudentSummary,
)
from app.services import notify


def _not_found() -> AppError:
    return AppError(404, "NOT_FOUND")


# --- Öğrenci tarafı -------------------------------------------------------------------


def authorize_request_token(token: str, install_id: str | None) -> tuple[int, DeviceInfo]:
    """device_request_token'ı doğrular; yalnızca token'ın verildiği cihazdan kullanılabilir."""
    payload = decode_token(token, "device_request")
    device = DeviceInfo.model_validate((payload.extra or {}).get("device"))
    if install_id != device.install_id:
        raise forbidden("DEVICE_MISMATCH")
    return payload.sub, device


async def _ensure_device_free(db: AsyncSession, user_id: int, device: DeviceInfo) -> None:
    """Yeni cihaz başka bir öğrencinin aktif cihazı olamaz (FR-12)."""
    owner = Device.install_id == device.install_id
    if device.hardware_id:
        owner = owner | (Device.hardware_id == device.hardware_id)
    taken = await db.scalar(
        select(Device.id).where(Device.is_active, Device.user_id != user_id, owner).limit(1)
    )
    if taken:
        raise AppError(409, "DEVICE_TAKEN", "Bu cihaz başka bir öğrenci hesabına bağlı")


def _new_device(req: DeviceChangeRequest) -> DeviceSummary | None:
    if req.new_platform is None:
        return None
    return DeviceSummary(platform=req.new_platform, model=req.new_model)


def _my_request(req: DeviceChangeRequest) -> MyDeviceRequest:
    return MyDeviceRequest(
        id=req.id,
        kind=req.kind,
        status=req.status,
        message=req.message,
        new_device=_new_device(req),
        created_at=req.created_at,
        decided_at=req.decided_at,
        used_at=req.used_at,
    )


def _limit_requests(user_id: int) -> None:
    """Her talep yeniden bildirim gönderir: öğrenci başına sınırlı."""
    settings = get_settings()
    limiter.hit(
        f"device-request:{user_id}",
        settings.device_request_limit_per_user,
        settings.rate_limit_window_seconds,
    )


async def create_or_update(
    db: AsyncSession, token: str, install_id: str | None, body: CreateDeviceRequest
) -> MyDeviceRequestResponse:
    user_id, device = authorize_request_token(token, install_id)
    _limit_requests(user_id)
    user = await db.get(User, user_id)
    if user is None or not user.is_active or not user.is_student:
        raise forbidden()
    await _ensure_device_free(db, user_id, device)

    values = {
        # Bekleyen bir izin talebi varsa yeni cihazdan gelen talebe dönüşür.
        "kind": DeviceRequestKind.NEW_DEVICE,
        "new_install_id": device.install_id,
        "new_hardware_id": device.hardware_id,
        "new_platform": device.platform,
        "new_model": device.model,
        "new_fcm_token": body.fcm_token,
        "message": body.message,
    }
    # Öğrenci başına tek bekleyen talep: varsa güncellenir (partial unique index üzerinden).
    stmt = (
        insert(DeviceChangeRequest)
        .values(user_id=user_id, **values)
        .on_conflict_do_update(
            index_elements=[DeviceChangeRequest.user_id],
            # Parametreli koşul partial index ile eşleşmez; index tanımındaki literal kullanılmalı.
            index_where=text("status = 'pending'"),
            set_={**values, "created_at": datetime.now(UTC)},
        )
        .returning(DeviceChangeRequest)
    )
    req = (await db.scalars(stmt, execution_options={"populate_existing": True})).one()
    await db.commit()
    # FR-14: dersin öğretmenlerine; hiç dersi yoksa super admin'e
    recipients = await _course_teachers(db, user_id) or await _super_admins(db)
    notify.enqueue(db, _request_notes(recipients, user, req.id))

    return MyDeviceRequestResponse(
        request=_my_request(req),
        device_request_token=create_device_request_token(
            user_id, device.model_dump(mode="json"), DEVICE_REQUEST_STATUS_LIFETIME
        ),
    )


async def get_mine(db: AsyncSession, token: str, install_id: str | None) -> MyDeviceRequestResponse:
    """Bu cihazdan gönderilen en son talep."""
    user_id, device = authorize_request_token(token, install_id)
    req = await db.scalar(
        select(DeviceChangeRequest)
        .where(
            DeviceChangeRequest.user_id == user_id,
            DeviceChangeRequest.new_install_id == device.install_id,
        )
        .order_by(DeviceChangeRequest.created_at.desc(), DeviceChangeRequest.id.desc())
        .limit(1)
    )
    return MyDeviceRequestResponse(request=_my_request(req) if req else None)


# --- Bildirim alıcıları -------------------------------------------------------------


async def _super_admins(db: AsyncSession) -> list[int]:
    return list(
        await db.scalars(select(User.id).where(User.role == UserRole.SUPER_ADMIN, User.is_active))
    )


async def _course_teachers(db: AsyncSession, student_id: int) -> list[int]:
    return list(
        await db.scalars(
            select(Course.teacher_id)
            .distinct()
            .join(Enrollment, Enrollment.course_id == Course.id)
            .join(Term, Term.id == Course.term_id)
            .where(
                Enrollment.student_id == student_id,
                Enrollment.left_at.is_(None),
                Term.is_active,
            )
        )
    )


def _request_notes(recipients: Iterable[int], student: User, request_id: int) -> list[notify.Note]:
    name = f"{student.first_name} {student.last_name}"
    return [
        notify.Note(
            uid, notify.Kind.DEVICE_REQUEST, {"name": name}, {"request_id": str(request_id)}
        )
        for uid in recipients
    ]


def _decision_note(req: DeviceChangeRequest, approved: bool) -> notify.Note:
    """Yeni cihaz talebinde bildirim, talebi gönderen yeni cihaza (talepteki token) gider."""
    tokens = (
        ((req.new_fcm_token,) if req.new_fcm_token else ())
        if req.kind is DeviceRequestKind.NEW_DEVICE
        else None
    )
    kind = notify.Kind.DEVICE_REQUEST_APPROVED if approved else notify.Kind.DEVICE_REQUEST_REJECTED
    return notify.Note(req.user_id, kind, {}, {"request_kind": req.kind.value}, tokens)


# --- Öğrenci: mevcut cihazdan izin talebi -------------------------------------------


async def _latest_transfer(db: AsyncSession, user_id: int) -> DeviceChangeRequest | None:
    return await db.scalar(
        select(DeviceChangeRequest)
        .where(
            DeviceChangeRequest.user_id == user_id,
            DeviceChangeRequest.kind == DeviceRequestKind.TRANSFER,
        )
        .order_by(DeviceChangeRequest.created_at.desc(), DeviceChangeRequest.id.desc())
        .limit(1)
    )


async def create_transfer(db: AsyncSession, student: User, message: str) -> MyDeviceRequest:
    """Öğrenci, giriş yaptığı (bağlı) cihazdan cihaz değiştirmek için izin ister."""
    _limit_requests(student.id)
    pending = await db.scalar(
        select(DeviceChangeRequest)
        .where(
            DeviceChangeRequest.user_id == student.id,
            DeviceChangeRequest.status == DeviceRequestStatus.PENDING,
        )
        .with_for_update()
    )
    if pending is not None and pending.kind is DeviceRequestKind.NEW_DEVICE:
        raise AppError(409, "DEVICE_REQUEST_PENDING", "Bekleyen bir cihaz talebin var")
    unused = await db.scalar(
        select(DeviceChangeRequest.id).where(
            DeviceChangeRequest.user_id == student.id,
            DeviceChangeRequest.kind == DeviceRequestKind.TRANSFER,
            DeviceChangeRequest.status == DeviceRequestStatus.APPROVED,
            DeviceChangeRequest.used_at.is_(None),
        )
    )
    if unused is not None:
        raise AppError(
            409, "TRANSFER_ALREADY_APPROVED", "Onaylanmış, henüz kullanılmamış bir iznin var"
        )

    if pending is not None:  # bekleyen izin talebi: sebep güncellenir
        pending.message = message
        pending.created_at = datetime.now(UTC)
        req = pending
    else:
        req = DeviceChangeRequest(
            user_id=student.id, kind=DeviceRequestKind.TRANSFER, message=message
        )
        db.add(req)
    try:
        await db.commit()
    except IntegrityError as exc:  # aynı anda iki talep
        await db.rollback()
        raise AppError(409, "DEVICE_REQUEST_PENDING", "Bekleyen bir cihaz talebin var") from exc
    await db.refresh(req)
    # FR-17: izin talebine yalnızca super admin karar verir → bildirim de ona
    notify.enqueue(db, _request_notes(await _super_admins(db), student, req.id))
    return _my_request(req)


async def my_transfer(db: AsyncSession, student: User) -> MyDeviceRequest | None:
    req = await _latest_transfer(db, student.id)
    return _my_request(req) if req else None


# --- Öğretmen tarafı ------------------------------------------------------------------


def can_decide(actor: User, kind: DeviceRequestKind) -> bool:
    """Öğrencinin mevcut cihazından istediği izne yalnızca super admin karar verir (FR-17).
    Yeni cihazdan giriş talebine dersin öğretmeni de karar verebilir (FR-14)."""
    return kind is not DeviceRequestKind.TRANSFER or actor.role is UserRole.SUPER_ADMIN


def visible_students(actor: User, student_id: SQLColumnExpression[int]) -> ColumnElement[bool]:
    """`actor`'ün cihaz taleplerini görüp karar verebileceği öğrenciler (FR-14).

    Öğretmen: öğrencinin aktif dönemde kayıtlı olduğu derslerin öğretmeni.
    Super admin: tümü (hiç dersi olmayan öğrencilerin talepleri ona düşer).
    """
    if actor.role is UserRole.SUPER_ADMIN:
        return true()
    taught_students = (
        select(Enrollment.student_id)
        .join(Course, Course.id == Enrollment.course_id)
        .join(Term, Term.id == Course.term_id)
        .where(Course.teacher_id == actor.id, Enrollment.left_at.is_(None), Term.is_active)
    )
    return student_id.in_(taught_students)


async def list_for_admin(
    db: AsyncSession, actor: User, status: DeviceRequestStatus | None
) -> list[AdminDeviceRequest]:
    student = aliased(User)
    decider = aliased(User)
    old = aliased(Device)
    query = (
        select(DeviceChangeRequest, student, old, decider)
        .join(student, student.id == DeviceChangeRequest.user_id)
        .outerjoin(old, (old.user_id == student.id) & old.is_active)
        .outerjoin(decider, decider.id == DeviceChangeRequest.decided_by)
        .where(visible_students(actor, student.id))
        .order_by(DeviceChangeRequest.created_at.desc())
        .limit(200)
    )
    if status is not None:
        query = query.where(DeviceChangeRequest.status == status)

    result = []
    for req, stu, old_device, dec in (await db.execute(query)).all():
        result.append(
            AdminDeviceRequest(
                id=req.id,
                status=req.status,
                message=req.message,
                student=StudentSummary.model_validate(stu, from_attributes=True),
                old_device=DeviceSummary.model_validate(old_device, from_attributes=True)
                if old_device
                else None,
                kind=req.kind,
                new_device=_new_device(req),
                used_at=req.used_at,
                created_at=req.created_at,
                decided_at=req.decided_at,
                decided_by_name=f"{dec.first_name} {dec.last_name}" if dec else None,
                can_decide=can_decide(actor, req.kind),
            )
        )
    return result


async def _lock_pending(db: AsyncSession, actor: User, request_id: int) -> DeviceChangeRequest:
    req = await db.scalar(
        select(DeviceChangeRequest)
        .where(
            DeviceChangeRequest.id == request_id,
            visible_students(actor, DeviceChangeRequest.user_id),
        )
        .with_for_update()
    )
    if req is None:
        raise _not_found()
    if not can_decide(actor, req.kind):
        raise AppError(
            403, "SUPER_ADMIN_ONLY", "Bu talebi yalnızca sistem yöneticisi onaylayabilir"
        )
    if req.status is not DeviceRequestStatus.PENDING:
        # İlk karar geçerlidir (FR-14).
        raise AppError(409, "REQUEST_ALREADY_DECIDED", "Bu talep zaten karara bağlandı")
    return req


async def approve(db: AsyncSession, actor: User, request_id: int) -> None:
    """Yeni cihaz talebi: tek transaction'da eski cihazı pasifle, token_version++, yeni cihazı
    bağla (FR-15). İzin talebi: cihaz değişmez; tek seferlik "başka cihazdan giriş" izni doğar,
    öğrenci eski cihazından çıkış yapınca yeni cihazda kullanır (device_lock)."""
    req = await _lock_pending(db, actor, request_id)
    if req.kind is DeviceRequestKind.TRANSFER:
        req.status = DeviceRequestStatus.APPROVED
        req.decided_by = actor.id
        req.decided_at = datetime.now(UTC)
        await db.commit()
        notify.enqueue(db, [_decision_note(req, approved=True)])
        return
    if req.new_install_id is None or req.new_platform is None:  # yeni cihaz talebinde hep dolu
        raise AppError(409, "REQUEST_INCOMPLETE")
    # Girişlerle aynı kilit: onay sırasında aynı öğrencinin girişi araya giremez.
    user = (await db.scalars(select(User).where(User.id == req.user_id).with_for_update())).one()

    await _ensure_device_free(
        db,
        user.id,
        DeviceInfo(
            install_id=req.new_install_id,
            hardware_id=req.new_hardware_id,
            platform=req.new_platform,
        ),
    )

    now = datetime.now(UTC)
    old_devices = await db.scalars(
        select(Device).where(Device.user_id == user.id, Device.is_active)
    )
    old_ids = []
    for device in old_devices:
        device.is_active = False
        device.revoked_at = now
        old_ids.append(device.id)
    # Eski cihaz artık bildirim almaz
    await db.execute(delete(PushToken).where(PushToken.device_id.in_(old_ids)))
    await db.flush()  # partial unique index'ler yeni cihazdan önce boşalsın

    db.add(
        Device(
            user_id=user.id,
            install_id=req.new_install_id,
            hardware_id=req.new_hardware_id,
            platform=req.new_platform,
            model=req.new_model,
            fcm_token=req.new_fcm_token,
        )
    )
    user.token_version += 1  # eski cihazdaki tüm token'lar anında geçersiz
    req.status = DeviceRequestStatus.APPROVED
    req.decided_by = actor.id
    req.decided_at = now
    try:
        await db.commit()
    except IntegrityError as exc:
        await db.rollback()
        raise AppError(409, "DEVICE_TAKEN", "Bu cihaz başka bir öğrenci hesabına bağlı") from exc
    notify.enqueue(db, [_decision_note(req, approved=True)])


async def reject(db: AsyncSession, actor: User, request_id: int) -> None:
    req = await _lock_pending(db, actor, request_id)
    req.status = DeviceRequestStatus.REJECTED
    req.decided_by = actor.id
    req.decided_at = datetime.now(UTC)
    await db.commit()
    notify.enqueue(db, [_decision_note(req, approved=False)])


async def device_history(db: AsyncSession, actor: User, student_id: int) -> list[Device]:
    student = await db.scalar(
        select(User).where(
            User.id == student_id, User.role == UserRole.STUDENT, visible_students(actor, User.id)
        )
    )
    if student is None:
        raise _not_found()
    devices = await db.scalars(
        select(Device).where(Device.user_id == student_id).order_by(Device.bound_at.desc())
    )
    return list(devices)

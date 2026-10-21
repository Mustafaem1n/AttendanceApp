from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models import Term
from app.schemas.courses import TermCreate, TermUpdate


async def get_active_term(db: AsyncSession) -> Term | None:
    return await db.scalar(select(Term).where(Term.is_active))


async def require_active_term(db: AsyncSession) -> Term:
    term = await get_active_term(db)
    if term is None:
        raise AppError(409, "NO_ACTIVE_TERM", "Aktif dönem tanımlı değil")
    return term


async def _save(db: AsyncSession, term: Term, make_active: bool) -> Term:
    try:
        if make_active:
            # Aktif dönem tek tanedir; partial unique index yarışları da engeller.
            others = Term.is_active if term.id is None else Term.is_active & (Term.id != term.id)
            await db.execute(update(Term).where(others).values(is_active=False))
        term.is_active = make_active
        db.add(term)
        await db.commit()
    except IntegrityError as exc:
        await db.rollback()
        code = "TERM_NAME_TAKEN" if "uq_terms_name" in str(exc.orig) else "CONFLICT"
        raise AppError(409, code) from exc
    await db.refresh(term)
    return term


async def create_term(db: AsyncSession, body: TermCreate) -> Term:
    term = Term(name=body.name, start_date=body.start_date, end_date=body.end_date)
    return await _save(db, term, body.is_active)


async def update_term(db: AsyncSession, term_id: int, body: TermUpdate) -> Term:
    term = await db.get(Term, term_id)
    if term is None:
        raise AppError(404, "NOT_FOUND")
    term.name = body.name
    term.start_date = body.start_date
    term.end_date = body.end_date
    return await _save(db, term, body.is_active)

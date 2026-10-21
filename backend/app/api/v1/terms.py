from fastapi import APIRouter, status
from sqlalchemy import select

from app.core.deps import CurrentUser, DbSession, SuperAdmin, Teacher
from app.models import Term
from app.schemas.courses import TermCreate, TermOut, TermUpdate
from app.services import terms as term_service

router = APIRouter(tags=["terms"])


@router.get("/terms/active")
async def active_term(db: DbSession, _: CurrentUser) -> TermOut | None:
    term = await term_service.get_active_term(db)
    return TermOut.model_validate(term, from_attributes=True) if term else None


@router.get("/admin/terms")
async def list_terms(db: DbSession, _: Teacher) -> list[TermOut]:
    """Eski dönemler arşivde görüntülenebilsin diye öğretmenler de listeleyebilir."""
    terms = await db.scalars(select(Term).order_by(Term.start_date.desc()))
    return [TermOut.model_validate(t, from_attributes=True) for t in terms]


@router.post("/admin/terms", status_code=status.HTTP_201_CREATED)
async def create_term(body: TermCreate, db: DbSession, _: SuperAdmin) -> TermOut:
    term = await term_service.create_term(db, body)
    return TermOut.model_validate(term, from_attributes=True)


@router.put("/admin/terms/{term_id}")
async def update_term(term_id: int, body: TermUpdate, db: DbSession, _: SuperAdmin) -> TermOut:
    term = await term_service.update_term(db, term_id, body)
    return TermOut.model_validate(term, from_attributes=True)

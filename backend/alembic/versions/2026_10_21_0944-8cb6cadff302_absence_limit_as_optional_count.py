"""absence limit as optional count

Revision ID: 8cb6cadff302
Revises: 54df2f2b8412
Create Date: 2026-10-21 09:44:48.882282

"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = "8cb6cadff302"
down_revision: Union[str, Sequence[str], None] = "54df2f2b8412"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Yüzdelik sınır yerine opsiyonel devamsızlık hakkı (oturum sayısı).

    Mevcut yüzdeler sayıya çevrilemez (planlanan oturum hesabı kaldırıldı) → NULL (sınır yok).
    """
    # Eski CHECK (ck_courses_absence_limit) kolonla birlikte düşer.
    op.drop_column("courses", "absence_limit_pct")
    op.add_column("courses", sa.Column("absence_limit", sa.SmallInteger(), nullable=True))
    op.create_check_constraint(op.f("ck_courses_absence_limit"), "courses", "absence_limit >= 0")


def downgrade() -> None:
    op.drop_column("courses", "absence_limit")
    op.add_column(
        "courses",
        sa.Column("absence_limit_pct", sa.SmallInteger(), server_default="30", nullable=False),
    )
    op.create_check_constraint(
        op.f("ck_courses_absence_limit"), "courses", "absence_limit_pct BETWEEN 0 AND 100"
    )

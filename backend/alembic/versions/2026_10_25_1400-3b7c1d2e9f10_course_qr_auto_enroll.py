"""course qr_auto_enroll

Revision ID: 3b7c1d2e9f10
Revises: 661c36899626
Create Date: 2026-10-25 14:00:00

"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = "3b7c1d2e9f10"
down_revision: Union[str, Sequence[str], None] = "661c36899626"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "courses",
        sa.Column("qr_auto_enroll", sa.Boolean(), server_default="true", nullable=False),
    )


def downgrade() -> None:
    op.drop_column("courses", "qr_auto_enroll")

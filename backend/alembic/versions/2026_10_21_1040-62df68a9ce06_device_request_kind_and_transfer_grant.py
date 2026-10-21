"""device request kind and transfer grant

Revision ID: 62df68a9ce06
Revises: 8cb6cadff302
Create Date: 2026-10-21 10:40:28.472668

"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

# revision identifiers, used by Alembic.
revision: str = "62df68a9ce06"
down_revision: Union[str, Sequence[str], None] = "8cb6cadff302"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    # add_column enum tipini kendisi oluşturmaz.
    sa.Enum("new_device", "transfer", name="device_request_kind").create(op.get_bind())
    op.add_column(
        "device_change_requests",
        sa.Column(
            "kind",
            sa.Enum("new_device", "transfer", name="device_request_kind"),
            server_default="new_device",
            nullable=False,
        ),
    )
    op.add_column(
        "device_change_requests", sa.Column("used_at", sa.DateTime(timezone=True), nullable=True)
    )
    op.alter_column(
        "device_change_requests",
        "new_install_id",
        existing_type=sa.VARCHAR(length=64),
        nullable=True,
    )
    op.alter_column(
        "device_change_requests",
        "new_platform",
        existing_type=postgresql.ENUM("android", "ios", "web", name="platform"),
        nullable=True,
    )
    # ### end Alembic commands ###


def downgrade() -> None:
    """Downgrade schema."""
    # Yeni cihazı olmayan izin talepleri NOT NULL'a dönüşte sığmaz.
    op.execute("DELETE FROM device_change_requests WHERE kind = 'transfer'")
    op.alter_column(
        "device_change_requests",
        "new_platform",
        existing_type=postgresql.ENUM("android", "ios", "web", name="platform"),
        nullable=False,
    )
    op.alter_column(
        "device_change_requests",
        "new_install_id",
        existing_type=sa.VARCHAR(length=64),
        nullable=False,
    )
    op.drop_column("device_change_requests", "used_at")
    op.drop_column("device_change_requests", "kind")
    sa.Enum(name="device_request_kind").drop(op.get_bind())

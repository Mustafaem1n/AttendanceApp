"""data integrity checks and cleanup indexes

Revision ID: 661c36899626
Revises: fe4518f45529
Create Date: 2026-10-24 11:50:50.911236

"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = "661c36899626"
down_revision: Union[str, Sequence[str], None] = "fe4518f45529"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


CHECKS = [
    # (tablo, ad, koşul)
    ("users", "email_lowercase", "email = lower(email)"),
    ("users", "student_no_role", "(role = 'student') = (student_no IS NOT NULL)"),
    ("users", "locale", "locale IN ('tr', 'en')"),
    ("push_tokens", "locale", "locale IN ('tr', 'en')"),
    ("attendance_sessions", "times", "started_at < ends_at"),
]

INDEXES = [
    ("refresh_tokens", "ix_refresh_tokens_expires_at", "expires_at"),
    ("scan_attempts", "ix_scan_attempts_created_at", "created_at"),
    ("notifications_log", "ix_notifications_log_sent_at", "sent_at"),
]


def upgrade() -> None:
    """API'nin uyguladığı kuralları veritabanına taşır + temizlik görevi için indeksler.

    Var olan veri önce düzeltilir (e-posta küçük harf); düzeltilemeyen bir ihlal varsa
    migration açık bir hatayla durur (sessizce veri silinmez).
    """
    conn = op.get_bind()
    clash = conn.execute(
        sa.text("SELECT lower(email) FROM users GROUP BY lower(email) HAVING count(*) > 1")
    ).first()
    if clash:
        raise RuntimeError(f"Büyük/küçük harf farkıyla tekrar eden e-posta: {clash[0]}")
    op.execute("UPDATE users SET email = lower(email) WHERE email <> lower(email)")
    op.execute("UPDATE users SET locale = 'tr' WHERE locale NOT IN ('tr', 'en')")
    op.execute("UPDATE push_tokens SET locale = 'tr' WHERE locale NOT IN ('tr', 'en')")
    # Öğretmen/super admin'de öğrenci no olmamalı; öğrencide eksikse elle düzeltilmeli.
    op.execute("UPDATE users SET student_no = NULL WHERE role <> 'student'")
    missing = conn.execute(
        sa.text("SELECT id FROM users WHERE role = 'student' AND student_no IS NULL")
    ).first()
    if missing:
        raise RuntimeError(f"Öğrenci numarası olmayan öğrenci: id={missing[0]}")

    for table, name, condition in CHECKS:
        op.create_check_constraint(op.f(f"ck_{table}_{name}"), table, condition)
    for table, name, column in INDEXES:
        op.create_index(name, table, [column])


def downgrade() -> None:
    for table, name, _ in reversed(INDEXES):
        op.drop_index(name, table_name=table)
    for table, name, _ in reversed(CHECKS):
        op.drop_constraint(op.f(f"ck_{table}_{name}"), table, type_="check")

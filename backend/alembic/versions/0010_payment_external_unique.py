"""s14: уникальный payments.external_id — идемпотентность продаж Staff и покупок сторов даже при гонке

Revision ID: 0010
Revises: 0009
"""
from alembic import op


revision = '0010'
down_revision = '0009'
branch_labels = None
depends_on = None


def upgrade() -> None:
    # если дубли уже успели появиться (двойной тап до s14) — оставляем id только у первого платежа,
    # сами платежи не трогаем: их видно в отчётах и кассе
    op.execute("""
        UPDATE payments p SET external_id = NULL
        WHERE external_id IS NOT NULL
          AND EXISTS (SELECT 1 FROM payments q WHERE q.external_id = p.external_id AND q.id < p.id)
    """)
    op.create_index('ux_payments_external_id', 'payments', ['external_id'], unique=True)


def downgrade() -> None:
    op.drop_index('ux_payments_external_id', table_name='payments')

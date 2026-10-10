"""remove belts: поясов нет (решение заказчика 11.10), остаются только ачивки

Пояса жили только в настройке `belts` (таблица settings) — удаляем ключ.

Revision ID: 0005
Revises: 0004
"""
from alembic import op


revision = '0005'
down_revision = '0004'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute("DELETE FROM settings WHERE key = 'belts'")


def downgrade() -> None:
    # код поясов удалён — восстанавливать настройку незачем
    pass

"""s17: Telegram-бот — привязка сотрудников и очередь отправки

Revision ID: 0013
Revises: 0012
"""
import sqlalchemy as sa
from alembic import op

revision = '0013'
down_revision = '0012'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('staff', sa.Column('tg_chat_id', sa.BigInteger(), unique=True))
    op.add_column('staff', sa.Column('tg_username', sa.String(64)))
    op.add_column('staff', sa.Column('tg_link_code', sa.String(16), unique=True))
    op.add_column('staff', sa.Column('tg_link_expires', sa.DateTime(timezone=True)))
    op.add_column('staff', sa.Column('tg_prefs', sa.JSON(), nullable=False, server_default='{}'))
    op.create_table(
        'tg_outbox',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('kind', sa.String(20), nullable=False),
        sa.Column('status', sa.String(8), nullable=False),
        sa.Column('chat_id', sa.BigInteger()),
        sa.Column('staff_id', sa.Integer(), sa.ForeignKey('staff.id', ondelete='SET NULL')),
        sa.Column('text', sa.Text(), nullable=False),
        sa.Column('markup', sa.JSON()),
        sa.Column('meta', sa.JSON(), nullable=False, server_default='{}'),
        sa.Column('attempts', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('next_try_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column('error', sa.String(300), nullable=False, server_default=''),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column('sent_at', sa.DateTime(timezone=True)),
    )
    op.create_index('ix_tg_outbox_status_next', 'tg_outbox', ['status', 'next_try_at'])


def downgrade() -> None:
    op.drop_index('ix_tg_outbox_status_next', table_name='tg_outbox')
    op.drop_table('tg_outbox')
    for c in ('tg_prefs', 'tg_link_expires', 'tg_link_code', 'tg_username', 'tg_chat_id'):
        op.drop_column('staff', c)

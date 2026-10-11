"""ai paid (s12): подписка IAP, журнал событий сторов, журнал расходов ИИ, прогресс плана, пробные анализы

Revision ID: 0008
Revises: 0007
"""
from alembic import op
import sqlalchemy as sa


revision = '0008'
down_revision = '0007'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('users', sa.Column('ai_free_used', sa.Integer(), server_default='0', nullable=False))
    op.add_column('ai_plans', sa.Column('progress', sa.JSON(), server_default='{}', nullable=False))
    op.add_column('ai_plans', sa.Column('edited_by', sa.Integer(), sa.ForeignKey('staff.id', ondelete='SET NULL')))
    op.add_column('ai_plans', sa.Column('edited_at', sa.DateTime(timezone=True)))
    op.create_table(
        'ai_subscriptions',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('user_id', sa.Integer(), sa.ForeignKey('users.id', ondelete='CASCADE'), nullable=False, unique=True),
        sa.Column('platform', sa.String(8), nullable=False),
        sa.Column('store_ref', sa.String(600), nullable=False),
        sa.Column('product_id', sa.String(40), nullable=False),
        sa.Column('status', sa.String(10), nullable=False),
        sa.Column('expires_at', sa.DateTime(timezone=True)),
        sa.Column('auto_renew', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column('last_tx_id', sa.String(100)),
        sa.Column('started_at', sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column('updated_at', sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.UniqueConstraint('platform', 'store_ref'),
    )
    op.create_table(
        'ai_iap_events',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('source', sa.String(8), nullable=False),
        sa.Column('event_id', sa.String(100), nullable=False, unique=True),
        sa.Column('kind', sa.String(60), nullable=False, server_default=''),
        sa.Column('user_id', sa.Integer(), sa.ForeignKey('users.id', ondelete='SET NULL')),
        sa.Column('result', sa.String(20), nullable=False, server_default=''),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )
    op.create_table(
        'ai_cost_log',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('user_id', sa.Integer(), sa.ForeignKey('users.id', ondelete='SET NULL'), index=True),
        sa.Column('kind', sa.String(12), nullable=False),
        sa.Column('model', sa.String(60), nullable=False, server_default=''),
        sa.Column('prompt_tokens', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('completion_tokens', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('cost_micro_usd', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('ok', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column('free', sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )
    op.create_index('ix_ai_cost_created', 'ai_cost_log', ['created_at'])


def downgrade() -> None:
    op.drop_index('ix_ai_cost_created', table_name='ai_cost_log')
    op.drop_table('ai_cost_log')
    op.drop_table('ai_iap_events')
    op.drop_table('ai_subscriptions')
    op.drop_column('ai_plans', 'edited_at')
    op.drop_column('ai_plans', 'edited_by')
    op.drop_column('ai_plans', 'progress')
    op.drop_column('users', 'ai_free_used')

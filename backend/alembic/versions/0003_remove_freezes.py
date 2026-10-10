"""remove freezes (s9): заморозки абонементов и стрика убраны полностью

Уже подтверждённые заморозки ранее сдвинули ends_on абонементов — эти дни клиентам оставляем
(дата окончания не трогается), удаляются только сами записи заморозок и лимиты.

Revision ID: 0003
Revises: 0002
"""
from alembic import op
import sqlalchemy as sa


revision = '0003'
down_revision = '0002'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.drop_index('ix_membership_freezes_membership_id', table_name='membership_freezes')
    op.drop_table('membership_freezes')
    op.drop_column('plans', 'freeze_limit')
    op.drop_column('plans', 'freeze_max_days')
    op.drop_column('memberships', 'freeze_limit')
    op.drop_column('memberships', 'freeze_max_days')
    op.drop_column('streak_state', 'freezes_used_month')
    op.drop_column('streak_state', 'freeze_month')
    op.execute("DELETE FROM settings WHERE key = 'streak_freezes_per_month'")
    # уведомления о заморозках в ленте клиентов больше не к чему привязать
    op.execute("DELETE FROM notifications WHERE kind = 'freeze'")


def downgrade() -> None:
    op.add_column('streak_state', sa.Column('freeze_month', sa.String(length=7), nullable=True))
    op.add_column('streak_state', sa.Column('freezes_used_month', sa.Integer(), nullable=False, server_default='0'))
    op.add_column('memberships', sa.Column('freeze_max_days', sa.Integer(), nullable=False, server_default='14'))
    op.add_column('memberships', sa.Column('freeze_limit', sa.Integer(), nullable=False, server_default='1'))
    op.add_column('plans', sa.Column('freeze_max_days', sa.Integer(), nullable=False, server_default='14'))
    op.add_column('plans', sa.Column('freeze_limit', sa.Integer(), nullable=False, server_default='1'))
    op.create_table(
        'membership_freezes',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('membership_id', sa.Integer(), nullable=False),
        sa.Column('reason', sa.String(length=300), nullable=False),
        sa.Column('start_date', sa.Date(), nullable=False),
        sa.Column('days', sa.Integer(), nullable=False),
        sa.Column('end_date', sa.Date(), nullable=False),
        sa.Column('status', sa.String(length=12), nullable=False),
        sa.Column('decided_by', sa.Integer(), nullable=True),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
        sa.ForeignKeyConstraint(['decided_by'], ['staff.id'], ondelete='SET NULL'),
        sa.ForeignKeyConstraint(['membership_id'], ['memberships.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index('ix_membership_freezes_membership_id', 'membership_freezes', ['membership_id'])

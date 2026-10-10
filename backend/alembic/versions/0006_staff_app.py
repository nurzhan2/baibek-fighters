"""staff app (s10): вход сотрудника по телефону, отзыв токенов, комментарий к продаже, источник в журнале действий

Revision ID: 0006
Revises: 0005
"""
from alembic import op
import sqlalchemy as sa


revision = '0006'
down_revision = '0005'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('staff', sa.Column('phone', sa.String(length=32), nullable=True))
    op.create_unique_constraint('uq_staff_phone', 'staff', ['phone'])
    op.add_column('staff', sa.Column('token_version', sa.Integer(), nullable=False, server_default='0'))
    op.add_column('payments', sa.Column('comment', sa.String(length=200), nullable=False, server_default=''))
    op.add_column('audit_log', sa.Column('source', sa.String(length=12), nullable=False, server_default='admin'))
    op.create_index('ix_audit_created', 'audit_log', ['created_at'])


def downgrade() -> None:
    op.drop_index('ix_audit_created', table_name='audit_log')
    op.drop_column('audit_log', 'source')
    op.drop_column('payments', 'comment')
    op.drop_column('staff', 'token_version')
    op.drop_constraint('uq_staff_phone', 'staff', type_='unique')
    op.drop_column('staff', 'phone')

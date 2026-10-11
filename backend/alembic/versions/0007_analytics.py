"""analytics (s11): индексы для агрегатов за период, отметки «обзвонен»

Revision ID: 0007
Revises: 0006
"""
from alembic import op
import sqlalchemy as sa


revision = '0007'
down_revision = '0006'
branch_labels = None
depends_on = None

INDEXES = [
    ('ix_users_created', 'users', ['created_at']),
    ('ix_mem_ends', 'memberships', ['ends_on']),
    ('ix_pay_status_paid', 'payments', ['status', 'paid_at']),
    ('ix_att_section_date', 'attendances', ['section_id', 'date']),
    ('ix_att_slot_date', 'attendances', ['slot_id', 'date']),
    ('ix_att_profile_date', 'attendances', ['profile_id', 'date']),
    ('ix_audit_staff_created', 'audit_log', ['staff_id', 'created_at']),
]


def upgrade() -> None:
    for name, table, cols in INDEXES:
        op.create_index(name, table, cols)
    op.create_table(
        'call_marks',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('kind', sa.String(length=10), nullable=False),
        sa.Column('ref_id', sa.Integer(), nullable=False),
        sa.Column('staff_id', sa.Integer(), sa.ForeignKey('staff.id', ondelete='SET NULL'), nullable=True),
        sa.Column('note', sa.String(length=200), nullable=False, server_default=''),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )
    op.create_index('ix_call_marks_ref', 'call_marks', ['kind', 'ref_id', 'created_at'])


def downgrade() -> None:
    op.drop_index('ix_call_marks_ref', table_name='call_marks')
    op.drop_table('call_marks')
    for name, table, _ in reversed(INDEXES):
        op.drop_index(name, table_name=table)

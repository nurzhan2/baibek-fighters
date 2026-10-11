"""import (s13): партии импорта клиентов, пометка абонементов из импорта

Revision ID: 0009
Revises: 0008
"""
from alembic import op
import sqlalchemy as sa


revision = '0009'
down_revision = '0008'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'import_batches',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('staff_id', sa.Integer(), sa.ForeignKey('staff.id', ondelete='SET NULL')),
        sa.Column('filename', sa.String(200), nullable=False, server_default=''),
        sa.Column('report', sa.JSON(), nullable=False),
        sa.Column('undo', sa.JSON(), nullable=False),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column('rolled_back_at', sa.DateTime(timezone=True)),
    )
    op.add_column('memberships', sa.Column('source_batch_id', sa.Integer()))
    op.create_foreign_key('fk_mem_batch', 'memberships', 'import_batches', ['source_batch_id'], ['id'],
                          ondelete='SET NULL')


def downgrade() -> None:
    op.drop_constraint('fk_mem_batch', 'memberships', type_='foreignkey')
    op.drop_column('memberships', 'source_batch_id')
    op.drop_table('import_batches')

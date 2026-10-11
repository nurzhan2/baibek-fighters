"""s15: 2FA сотрудников (TOTP), согласия на обработку ПД и согласие родителя

Revision ID: 0011
Revises: 0010
"""
import sqlalchemy as sa
from alembic import op

revision = '0011'
down_revision = '0010'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('staff', sa.Column('totp_secret', sa.String(64)))
    op.add_column('staff', sa.Column('totp_enabled', sa.Boolean(), nullable=False, server_default='false'))
    op.add_column('staff', sa.Column('totp_last_step', sa.Integer(), nullable=False, server_default='0'))
    op.add_column('users', sa.Column('consent_at', sa.DateTime(timezone=True)))
    op.add_column('users', sa.Column('consent_version', sa.String(16)))
    op.add_column('profiles', sa.Column('parent_consent_at', sa.DateTime(timezone=True)))


def downgrade() -> None:
    op.drop_column('profiles', 'parent_consent_at')
    op.drop_column('users', 'consent_version')
    op.drop_column('users', 'consent_at')
    op.drop_column('staff', 'totp_last_step')
    op.drop_column('staff', 'totp_enabled')
    op.drop_column('staff', 'totp_secret')

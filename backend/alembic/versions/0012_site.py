"""s16: сайт зала — источник и удобное время заявки на пробное, согласие на ПД, отзывы

Revision ID: 0012
Revises: 0011
"""
import sqlalchemy as sa
from alembic import op

revision = '0012'
down_revision = '0011'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('trial_requests', sa.Column('source', sa.String(8), nullable=False, server_default='app'))
    op.add_column('trial_requests', sa.Column('preferred_time', sa.String(60), nullable=False, server_default=''))
    op.add_column('trial_requests', sa.Column('lang', sa.String(4), nullable=False, server_default='ru'))
    op.add_column('trial_requests', sa.Column('consent_at', sa.DateTime(timezone=True)))
    op.create_table(
        'reviews',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('author', sa.String(80), nullable=False),
        sa.Column('caption', sa.String(120), nullable=False, server_default=''),
        sa.Column('text', sa.Text(), nullable=False),
        sa.Column('text_kk', sa.Text(), nullable=False, server_default=''),
        sa.Column('rating', sa.Integer()),
        sa.Column('source_url', sa.String(300)),
        sa.Column('active', sa.Boolean(), nullable=False, server_default='true'),
        sa.Column('sort', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )


def downgrade() -> None:
    op.drop_table('reviews')
    op.drop_column('trial_requests', 'consent_at')
    op.drop_column('trial_requests', 'lang')
    op.drop_column('trial_requests', 'preferred_time')
    op.drop_column('trial_requests', 'source')

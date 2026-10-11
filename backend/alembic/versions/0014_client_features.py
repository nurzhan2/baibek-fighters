"""s18: промокоды, подарочные абонементы, соревнования, отказ от оценки тренировки

Revision ID: 0014
Revises: 0013
"""
import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = '0014'
down_revision = '0013'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'promo_codes',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('code', sa.String(32), nullable=False, unique=True),
        sa.Column('kind', sa.String(8), nullable=False),
        sa.Column('value', sa.Integer(), nullable=False),
        sa.Column('plan_ids', postgresql.ARRAY(sa.Integer()), nullable=False, server_default='{}'),
        sa.Column('section_ids', postgresql.ARRAY(sa.Integer()), nullable=False, server_default='{}'),
        sa.Column('starts_on', sa.Date()),
        sa.Column('ends_on', sa.Date()),
        sa.Column('max_uses', sa.Integer()),
        sa.Column('max_uses_per_user', sa.Integer()),
        sa.Column('new_only', sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column('active', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column('note', sa.String(200), nullable=False, server_default=''),
        sa.Column('created_by', sa.Integer(), sa.ForeignKey('staff.id', ondelete='SET NULL')),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )
    op.create_table(
        'gifts',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('code', sa.String(16), nullable=False, unique=True),
        sa.Column('buyer_user_id', sa.Integer(), sa.ForeignKey('users.id', ondelete='SET NULL'), index=True),
        sa.Column('plan_id', sa.Integer(), sa.ForeignKey('plans.id', ondelete='SET NULL')),
        sa.Column('plan_name', sa.String(120), nullable=False),
        sa.Column('amount', sa.Integer(), nullable=False),
        sa.Column('recipient_name', sa.String(120), nullable=False),
        sa.Column('recipient_phone', sa.String(32), nullable=False, index=True),
        sa.Column('message', sa.String(500), nullable=False, server_default=''),
        sa.Column('status', sa.String(10), nullable=False),
        sa.Column('expires_on', sa.Date(), nullable=False),
        sa.Column('redeemed_profile_id', sa.Integer(), sa.ForeignKey('profiles.id', ondelete='SET NULL')),
        sa.Column('membership_id', sa.Integer(), sa.ForeignKey('memberships.id', ondelete='SET NULL')),
        sa.Column('redeemed_at', sa.DateTime(timezone=True)),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )
    op.create_index('ix_gifts_status_exp', 'gifts', ['status', 'expires_on'])
    op.add_column('payments', sa.Column('promo_id', sa.Integer(),
                                        sa.ForeignKey('promo_codes.id', ondelete='SET NULL')))
    op.create_index('ix_payments_promo_id', 'payments', ['promo_id'])
    op.add_column('payments', sa.Column('discount', sa.Integer(), nullable=False, server_default='0'))
    op.add_column('payments', sa.Column('gift_id', sa.Integer()))
    op.create_foreign_key('fk_payments_gift', 'payments', 'gifts', ['gift_id'], ['id'], ondelete='SET NULL')
    op.add_column('attendances', sa.Column('rating_dismissed_at', sa.DateTime(timezone=True)))

    op.create_table(
        'tournaments',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('name', sa.String(160), nullable=False),
        sa.Column('name_kk', sa.String(160), nullable=False, server_default=''),
        sa.Column('date', sa.Date(), nullable=False),
        sa.Column('date_end', sa.Date()),
        sa.Column('city', sa.String(80), nullable=False, server_default=''),
        sa.Column('discipline', sa.String(80), nullable=False, server_default=''),
        sa.Column('section_id', sa.Integer(), sa.ForeignKey('sections.id', ondelete='SET NULL')),
        sa.Column('link_url', sa.String(300)),
        sa.Column('description', sa.Text(), nullable=False, server_default=''),
        sa.Column('description_kk', sa.Text(), nullable=False, server_default=''),
        sa.Column('apply_until', sa.Date()),
        sa.Column('active', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )
    op.create_index('ix_tournaments_date', 'tournaments', ['date'])
    op.create_table(
        'tournament_entries',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('tournament_id', sa.Integer(), sa.ForeignKey('tournaments.id', ondelete='CASCADE'), nullable=False,
                  index=True),
        sa.Column('profile_id', sa.Integer(), sa.ForeignKey('profiles.id', ondelete='CASCADE'), nullable=False,
                  index=True),
        sa.Column('status', sa.String(10), nullable=False),
        sa.Column('weight_class', sa.String(40), nullable=False, server_default=''),
        sa.Column('note', sa.String(300), nullable=False, server_default=''),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.UniqueConstraint('tournament_id', 'profile_id'),
    )
    op.create_table(
        'tournament_results',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('tournament_id', sa.Integer(), sa.ForeignKey('tournaments.id', ondelete='CASCADE'), nullable=False,
                  index=True),
        sa.Column('profile_id', sa.Integer(), sa.ForeignKey('profiles.id', ondelete='SET NULL'), index=True),
        sa.Column('fighter_name', sa.String(120), nullable=False),
        sa.Column('place', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('category', sa.String(80), nullable=False, server_default=''),
        sa.Column('photo_url', sa.String(300)),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )


def downgrade() -> None:
    op.drop_table('tournament_results')
    op.drop_table('tournament_entries')
    op.drop_index('ix_tournaments_date', table_name='tournaments')
    op.drop_table('tournaments')
    op.drop_column('attendances', 'rating_dismissed_at')
    op.drop_constraint('fk_payments_gift', 'payments', type_='foreignkey')
    op.drop_column('payments', 'gift_id')
    op.drop_column('payments', 'discount')
    op.drop_index('ix_payments_promo_id', table_name='payments')
    op.drop_column('payments', 'promo_id')
    op.drop_index('ix_gifts_status_exp', table_name='gifts')
    op.drop_table('gifts')
    op.drop_table('promo_codes')

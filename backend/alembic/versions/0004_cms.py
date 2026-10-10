"""cms (s9): всё про зал редактируется из админки

Секции (kk, фото, возраст), залы/площадки и исключения расписания на дату, тарифы (kk, аудитория, акция),
новости/баннеры (kk, кнопка, порядок), тренажёры; перенос старых контактов в новые ключи настроек.

Revision ID: 0004
Revises: 0003
"""
import json

from alembic import op
import sqlalchemy as sa


revision = '0004'
down_revision = '0003'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('sections', sa.Column('name_kk', sa.String(length=80), nullable=False, server_default=''))
    op.add_column('sections', sa.Column('description_kk', sa.Text(), nullable=False, server_default=''))
    op.add_column('sections', sa.Column('photo_url', sa.String(length=300), nullable=True))
    op.add_column('sections', sa.Column('age_min', sa.Integer(), nullable=True))
    op.add_column('sections', sa.Column('age_max', sa.Integer(), nullable=True))

    op.create_table(
        'rooms',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('name', sa.String(length=60), nullable=False),
        sa.Column('name_kk', sa.String(length=60), nullable=False, server_default=''),
        sa.Column('sort', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('active', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.PrimaryKeyConstraint('id'),
    )
    op.add_column('schedule_slots', sa.Column('room_id', sa.Integer(), nullable=True))
    op.create_foreign_key('schedule_slots_room_id_fkey', 'schedule_slots', 'rooms', ['room_id'], ['id'], ondelete='SET NULL')
    # текстовые «залы» из старых слотов → справочник залов
    op.execute("INSERT INTO rooms (name, sort) SELECT DISTINCT room, 0 FROM schedule_slots WHERE room <> ''")
    op.execute("UPDATE schedule_slots s SET room_id = r.id FROM rooms r WHERE s.room = r.name")

    op.add_column('slot_cancellations', sa.Column('kind', sa.String(length=8), nullable=False, server_default='cancel'))
    op.add_column('slot_cancellations', sa.Column('trainer_id', sa.Integer(), nullable=True))
    op.add_column('slot_cancellations', sa.Column('start_time', sa.Time(), nullable=True))
    op.add_column('slot_cancellations', sa.Column('end_time', sa.Time(), nullable=True))
    op.add_column('slot_cancellations', sa.Column('room_id', sa.Integer(), nullable=True))
    op.create_foreign_key('slot_cancellations_trainer_id_fkey', 'slot_cancellations', 'trainers', ['trainer_id'], ['id'],
                          ondelete='SET NULL')
    op.create_foreign_key('slot_cancellations_room_id_fkey', 'slot_cancellations', 'rooms', ['room_id'], ['id'],
                          ondelete='SET NULL')

    op.add_column('plans', sa.Column('name_kk', sa.String(length=120), nullable=False, server_default=''))
    op.add_column('plans', sa.Column('description_kk', sa.Text(), nullable=False, server_default=''))
    op.add_column('plans', sa.Column('audience', sa.String(length=8), nullable=False, server_default='all'))
    op.add_column('plans', sa.Column('old_price', sa.Integer(), nullable=True))
    op.add_column('plans', sa.Column('promo_label', sa.String(length=60), nullable=False, server_default=''))
    op.add_column('plans', sa.Column('promo_label_kk', sa.String(length=60), nullable=False, server_default=''))
    op.add_column('plans', sa.Column('promo_until', sa.Date(), nullable=True))
    op.execute("UPDATE plans SET audience = 'kids' WHERE section_ids && ARRAY(SELECT id FROM sections WHERE is_kids)")

    op.add_column('news', sa.Column('title_kk', sa.String(length=160), nullable=False, server_default=''))
    op.add_column('news', sa.Column('body_kk', sa.Text(), nullable=False, server_default=''))
    op.add_column('news', sa.Column('kind', sa.String(length=8), nullable=False, server_default='news'))
    op.add_column('news', sa.Column('button_label', sa.String(length=40), nullable=False, server_default=''))
    op.add_column('news', sa.Column('button_label_kk', sa.String(length=40), nullable=False, server_default=''))
    op.add_column('news', sa.Column('sort', sa.Integer(), nullable=False, server_default='0'))

    op.create_table(
        'equipment',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('name', sa.String(length=120), nullable=False),
        sa.Column('name_kk', sa.String(length=120), nullable=False, server_default=''),
        sa.Column('photo_url', sa.String(length=300), nullable=True),
        sa.Column('quantity', sa.Integer(), nullable=False, server_default='1'),
        sa.Column('muscle_group', sa.String(length=80), nullable=False, server_default=''),
        sa.Column('sort', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('active', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.PrimaryKeyConstraint('id'),
    )

    # контакты из старых ключей (до s9) → новые; цвета ТЗ v1 больше не используются (акцент — brand_accent)
    conn = op.get_bind()
    old = {k: v for k, v in conn.execute(sa.text(
        "SELECT key, value FROM settings WHERE key IN ('contact_phone','contact_address','contact_instagram')")).all()}

    def put(key, value):
        conn.execute(sa.text("INSERT INTO settings (key, value) VALUES (:k, CAST(:v AS json)) ON CONFLICT (key) DO NOTHING"),
                     {"k": key, "v": json.dumps(value, ensure_ascii=False)})

    if old.get('contact_phone'):
        put('phones', [old['contact_phone']])
    if old.get('contact_address'):
        put('address', old['contact_address'])
    if old.get('contact_instagram'):
        put('instagram', old['contact_instagram'])
    op.execute("DELETE FROM settings WHERE key IN ('contact_phone','contact_address','contact_instagram',"
               "'color_primary','color_accent','color_bg')")


def downgrade() -> None:
    op.drop_table('equipment')
    for c in ('sort', 'button_label_kk', 'button_label', 'kind', 'body_kk', 'title_kk'):
        op.drop_column('news', c)
    for c in ('promo_until', 'promo_label_kk', 'promo_label', 'old_price', 'audience', 'description_kk', 'name_kk'):
        op.drop_column('plans', c)
    op.drop_constraint('slot_cancellations_room_id_fkey', 'slot_cancellations', type_='foreignkey')
    op.drop_constraint('slot_cancellations_trainer_id_fkey', 'slot_cancellations', type_='foreignkey')
    op.execute("DELETE FROM slot_cancellations WHERE kind = 'change'")
    for c in ('room_id', 'end_time', 'start_time', 'trainer_id', 'kind'):
        op.drop_column('slot_cancellations', c)
    op.drop_constraint('schedule_slots_room_id_fkey', 'schedule_slots', type_='foreignkey')
    op.drop_column('schedule_slots', 'room_id')
    op.drop_table('rooms')
    for c in ('age_max', 'age_min', 'photo_url', 'description_kk', 'name_kk'):
        op.drop_column('sections', c)

"""Все таблицы проекта. Деньги — целые тенге, даты посещений — локальные (Asia/Almaty),
моменты времени — timestamptz (UTC)."""
from datetime import date, datetime, time
from typing import Any, Optional

from sqlalchemy import (
    ARRAY, JSON, BigInteger, Boolean, Date, DateTime, Float, ForeignKey, Integer, String, Text,
    Time, UniqueConstraint, func, Index,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db import Base


def _now():
    return func.now()


class User(Base):
    __tablename__ = "users"
    __table_args__ = (Index("ix_users_created", "created_at"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    phone: Mapped[str] = mapped_column(String(32), unique=True)
    lang: Mapped[str] = mapped_column(String(4), default="ru")
    referral_code: Mapped[str] = mapped_column(String(16), unique=True)
    hide_from_leaderboard: Mapped[bool] = mapped_column(Boolean, default=False)
    push_enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    onboarded: Mapped[bool] = mapped_column(Boolean, default=False)
    bonus_visits: Mapped[int] = mapped_column(Integer, default=0)  # реферальные посещения «в запасе»
    discount_percent: Mapped[int] = mapped_column(Integer, default=0)  # скидка на первую покупку
    token_version: Mapped[int] = mapped_column(Integer, default=0)
    ai_free_used: Mapped[int] = mapped_column(Integer, default=0, server_default="0")  # потрачено пробных анализов фото
    # s15: согласие на обработку ПД и пользовательское соглашение — когда и на какую версию документов
    consent_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    consent_version: Mapped[Optional[str]] = mapped_column(String(16))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())
    deleted_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))

    profiles: Mapped[list["Profile"]] = relationship(back_populates="user", order_by="Profile.id", lazy="selectin")


class Profile(Base):
    """Профиль-«человек»: у каждого пользователя есть свой (is_child=False) и детские.
    QR, абонементы, стрик и посещения привязаны к профилю."""
    __tablename__ = "profiles"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    is_child: Mapped[bool] = mapped_column(Boolean, default=False)
    name: Mapped[str] = mapped_column(String(120), default="")
    avatar_url: Mapped[Optional[str]] = mapped_column(String(300))
    birth_date: Mapped[Optional[date]] = mapped_column(Date)
    gender: Mapped[Optional[str]] = mapped_column(String(8))  # m / f
    height_cm: Mapped[Optional[int]] = mapped_column(Integer)
    weight_kg: Mapped[Optional[float]] = mapped_column(Float)
    experience: Mapped[Optional[str]] = mapped_column(String(16))  # newbie / 1_3 / 3_plus / pro
    goal: Mapped[Optional[str]] = mapped_column(String(24))  # lose_weight / get_fit / learn / compete
    section_ids: Mapped[list[int]] = mapped_column(ARRAY(Integer), default=list)  # интересы из онбординга
    target_weight_kg: Mapped[Optional[float]] = mapped_column(Float)
    target_date: Mapped[Optional[date]] = mapped_column(Date)
    weight_class: Mapped[Optional[str]] = mapped_column(String(32))
    parent_consent_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))  # согласие родителя (ребёнок)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())
    deleted_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))

    user: Mapped[User] = relationship(back_populates="profiles", lazy="joined")


class Trainer(Base):
    __tablename__ = "trainers"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(120))
    bio: Mapped[str] = mapped_column(Text, default="")
    regalia: Mapped[str] = mapped_column(Text, default="")
    photo_url: Mapped[Optional[str]] = mapped_column(String(300))
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    sort: Mapped[int] = mapped_column(Integer, default=0)


class Staff(Base):
    __tablename__ = "staff"
    id: Mapped[int] = mapped_column(primary_key=True)
    login: Mapped[str] = mapped_column(String(64), unique=True)
    password_hash: Mapped[str] = mapped_column(String(200))
    name: Mapped[str] = mapped_column(String(120))
    role: Mapped[str] = mapped_column(String(16))  # owner / admin / trainer
    # вход в приложение Baibek Staff (s10): телефон или логин + пароль; token_version отзывает выданные токены
    phone: Mapped[Optional[str]] = mapped_column(String(32), unique=True)
    token_version: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    trainer_id: Mapped[Optional[int]] = mapped_column(ForeignKey("trainers.id", ondelete="SET NULL"))
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    # 2FA веб-админки (TOTP, RFC 6238); last_step не даёт использовать один и тот же код дважды
    totp_secret: Mapped[Optional[str]] = mapped_column(String(64))
    totp_enabled: Mapped[bool] = mapped_column(Boolean, default=False, server_default="false")
    totp_last_step: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    # Telegram-бот (s17): chat_id после привязки по одноразовому коду; prefs — {вид уведомления: bool}, нет ключа = включено
    tg_chat_id: Mapped[Optional[int]] = mapped_column(BigInteger, unique=True)
    tg_username: Mapped[Optional[str]] = mapped_column(String(64))
    tg_link_code: Mapped[Optional[str]] = mapped_column(String(16), unique=True)
    tg_link_expires: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    tg_prefs: Mapped[dict] = mapped_column(JSON, default=dict, server_default="{}")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    trainer: Mapped[Optional[Trainer]] = relationship(lazy="joined")


class Section(Base):
    __tablename__ = "sections"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(80))
    name_kk: Mapped[str] = mapped_column(String(80), default="")
    description: Mapped[str] = mapped_column(Text, default="")
    description_kk: Mapped[str] = mapped_column(Text, default="")
    photo_url: Mapped[Optional[str]] = mapped_column(String(300))  # фото плитки секции (s9 CMS); нет — встроенное
    age_min: Mapped[Optional[int]] = mapped_column(Integer)  # возраст группы, «с 6 лет» / «6–12 лет»
    age_max: Mapped[Optional[int]] = mapped_column(Integer)
    color: Mapped[str] = mapped_column(String(9), default="#E10600")
    icon: Mapped[str] = mapped_column(String(32), default="sports_mma")
    capacity: Mapped[int] = mapped_column(Integer, default=20)
    requires_booking: Mapped[bool] = mapped_column(Boolean, default=False)
    is_kids: Mapped[bool] = mapped_column(Boolean, default=False)
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    sort: Mapped[int] = mapped_column(Integer, default=0)

    trainers: Mapped[list[Trainer]] = relationship(secondary="section_trainers", order_by="Trainer.id", lazy="selectin")


class SectionTrainer(Base):
    __tablename__ = "section_trainers"
    section_id: Mapped[int] = mapped_column(ForeignKey("sections.id", ondelete="CASCADE"), primary_key=True)
    trainer_id: Mapped[int] = mapped_column(ForeignKey("trainers.id", ondelete="CASCADE"), primary_key=True)


class Room(Base):
    """Зал / ринг / площадка — выбирается в слоте расписания (s9)."""
    __tablename__ = "rooms"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(60))
    name_kk: Mapped[str] = mapped_column(String(60), default="")
    sort: Mapped[int] = mapped_column(Integer, default=0)
    active: Mapped[bool] = mapped_column(Boolean, default=True)


class ScheduleSlot(Base):
    __tablename__ = "schedule_slots"
    id: Mapped[int] = mapped_column(primary_key=True)
    section_id: Mapped[int] = mapped_column(ForeignKey("sections.id", ondelete="CASCADE"), index=True)
    trainer_id: Mapped[Optional[int]] = mapped_column(ForeignKey("trainers.id", ondelete="SET NULL"))
    weekday: Mapped[int] = mapped_column(Integer)  # 0=Пн … 6=Вс
    start_time: Mapped[time] = mapped_column(Time)
    end_time: Mapped[time] = mapped_column(Time)
    room: Mapped[str] = mapped_column(String(60), default="")  # устаревшее текстовое поле (до s9), см. room_id
    room_id: Mapped[Optional[int]] = mapped_column(ForeignKey("rooms.id", ondelete="SET NULL"))
    capacity: Mapped[Optional[int]] = mapped_column(Integer)  # None = вместимость секции
    # Период действия нужен стрику: прошлое считается по тому расписанию, что действовало тогда.
    valid_from: Mapped[date] = mapped_column(Date, server_default=func.current_date())
    valid_to: Mapped[Optional[date]] = mapped_column(Date)

    section: Mapped[Section] = relationship(lazy="joined")
    trainer: Mapped[Optional[Trainer]] = relationship(lazy="joined")
    room_ref: Mapped[Optional[Room]] = relationship(lazy="joined")

    @property
    def room_name(self) -> str:
        return self.room_ref.name if self.room_ref is not None else self.room


class SlotCancellation(Base):
    """Исключение из недельного шаблона на конкретную дату: отмена (kind=cancel) или изменение
    (kind=change: другое время, тренер или зал). Название таблицы историческое — раньше были только отмены."""
    __tablename__ = "slot_cancellations"
    __table_args__ = (UniqueConstraint("slot_id", "date"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    slot_id: Mapped[int] = mapped_column(ForeignKey("schedule_slots.id", ondelete="CASCADE"))
    date: Mapped[date] = mapped_column(Date)
    kind: Mapped[str] = mapped_column(String(8), default="cancel", server_default="cancel")  # cancel / change
    trainer_id: Mapped[Optional[int]] = mapped_column(ForeignKey("trainers.id", ondelete="SET NULL"))
    start_time: Mapped[Optional[time]] = mapped_column(Time)
    end_time: Mapped[Optional[time]] = mapped_column(Time)
    room_id: Mapped[Optional[int]] = mapped_column(ForeignKey("rooms.id", ondelete="SET NULL"))
    reason: Mapped[str] = mapped_column(String(200), default="")
    created_by: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class Plan(Base):
    __tablename__ = "plans"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(120))
    name_kk: Mapped[str] = mapped_column(String(120), default="")
    description: Mapped[str] = mapped_column(Text, default="")
    description_kk: Mapped[str] = mapped_column(Text, default="")
    audience: Mapped[str] = mapped_column(String(8), default="all", server_default="all")  # all / adults / kids
    # акция: старая цена зачёркнута, ярлык «−20 % до 31.10»; после promo_until цена старая не показывается
    old_price: Mapped[Optional[int]] = mapped_column(Integer)
    promo_label: Mapped[str] = mapped_column(String(60), default="", server_default="")
    promo_label_kk: Mapped[str] = mapped_column(String(60), default="", server_default="")
    promo_until: Mapped[Optional[date]] = mapped_column(Date)
    section_ids: Mapped[list[int]] = mapped_column(ARRAY(Integer))  # несколько = комбо
    price: Mapped[int] = mapped_column(Integer)  # тенге
    visits: Mapped[Optional[int]] = mapped_column(Integer)  # None = безлимит
    duration_days: Mapped[int] = mapped_column(Integer, default=30)
    start_on_first_visit: Mapped[bool] = mapped_column(Boolean, default=False)
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    sort: Mapped[int] = mapped_column(Integer, default=0)


class Membership(Base):
    __tablename__ = "memberships"
    __table_args__ = (Index("ix_mem_ends", "ends_on"),)  # «кончается через ≤ 3 дня», продления за период
    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    plan_id: Mapped[Optional[int]] = mapped_column(ForeignKey("plans.id", ondelete="SET NULL"))
    name: Mapped[str] = mapped_column(String(120))  # снимок названия тарифа
    section_ids: Mapped[list[int]] = mapped_column(ARRAY(Integer))
    visits_total: Mapped[Optional[int]] = mapped_column(Integer)  # None = безлимит
    visits_left: Mapped[Optional[int]] = mapped_column(Integer)
    duration_days: Mapped[int] = mapped_column(Integer, default=30)
    starts_on: Mapped[Optional[date]] = mapped_column(Date)  # None пока не было первого посещения
    ends_on: Mapped[Optional[date]] = mapped_column(Date)
    status: Mapped[str] = mapped_column(String(12), default="active")  # active / expired / closed
    expiry_notified: Mapped[bool] = mapped_column(Boolean, default=False)
    # s13: абонемент создан импортом (чтобы повторный импорт обновлял его, а не плодил копии)
    source_batch_id: Mapped[Optional[int]] = mapped_column(
        ForeignKey("import_batches.id", ondelete="SET NULL", name="fk_mem_batch"))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    profile: Mapped[Profile] = relationship(lazy="joined")


class Payment(Base):
    __tablename__ = "payments"
    # выручка за период — диапазон по paid_at только среди оплаченных (аналитика s11)
    # external_id уникален (s14): повтор продажи Staff / покупки стора по тому же id не создаёт второй платёж даже в гонке
    __table_args__ = (Index("ix_pay_status_paid", "status", "paid_at"),
                      Index("ux_payments_external_id", "external_id", unique=True))
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"), index=True)
    profile_id: Mapped[Optional[int]] = mapped_column(ForeignKey("profiles.id", ondelete="SET NULL"), index=True)
    plan_id: Mapped[Optional[int]] = mapped_column(ForeignKey("plans.id", ondelete="SET NULL"))
    membership_id: Mapped[Optional[int]] = mapped_column(ForeignKey("memberships.id", ondelete="SET NULL"))
    amount: Mapped[int] = mapped_column(Integer)
    # mock / kaspi / freedompay / cash / transfer / kaspi_manual; Baibek Staff (s10): cash / kaspi_transfer / kaspi_qr
    method: Mapped[str] = mapped_column(String(16))
    status: Mapped[str] = mapped_column(String(10), default="pending")  # pending / paid / failed / refunded
    external_id: Mapped[Optional[str]] = mapped_column(String(100))
    staff_id: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))
    section_ids: Mapped[list[int]] = mapped_column(ARRAY(Integer), default=list)  # для выручки по секциям
    comment: Mapped[str] = mapped_column(String(200), default="", server_default="")  # чек-запись: «за ноябрь», «скидка»
    # s18: промокод (скидка в тенге — для аналитики) и подарочный абонемент (платёж за подарок абонемент не создаёт)
    promo_id: Mapped[Optional[int]] = mapped_column(ForeignKey("promo_codes.id", ondelete="SET NULL"), index=True)
    discount: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    gift_id: Mapped[Optional[int]] = mapped_column(ForeignKey("gifts.id", ondelete="SET NULL", name="fk_payments_gift"))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())
    paid_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))

    plan: Mapped[Optional[Plan]] = relationship(lazy="joined")


class Attendance(Base):
    __tablename__ = "attendances"
    # одна отметка на секцию в день — защита от двойного прохода
    __table_args__ = (UniqueConstraint("profile_id", "section_id", "date"), Index("ix_att_date", "date"),
                      # аналитика s11: срез по секции за период и загрузка конкретного занятия
                      Index("ix_att_section_date", "section_id", "date"), Index("ix_att_slot_date", "slot_id", "date"),
                      Index("ix_att_profile_date", "profile_id", "date"))
    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    membership_id: Mapped[Optional[int]] = mapped_column(ForeignKey("memberships.id", ondelete="SET NULL"))
    section_id: Mapped[int] = mapped_column(ForeignKey("sections.id", ondelete="CASCADE"), index=True)
    slot_id: Mapped[Optional[int]] = mapped_column(ForeignKey("schedule_slots.id", ondelete="SET NULL"))
    date: Mapped[date] = mapped_column(Date)
    checked_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())
    method: Mapped[str] = mapped_column(String(8), default="qr")  # qr / manual
    staff_id: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))
    # s18: клиент закрыл карточку «Как прошла тренировка?» без оценки — больше не показываем
    rating_dismissed_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))

    profile: Mapped[Profile] = relationship(lazy="joined")
    section: Mapped[Section] = relationship(lazy="joined")


class Booking(Base):
    __tablename__ = "bookings"
    id: Mapped[int] = mapped_column(primary_key=True)
    slot_id: Mapped[int] = mapped_column(ForeignKey("schedule_slots.id", ondelete="CASCADE"), index=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    date: Mapped[date] = mapped_column(Date)
    status: Mapped[str] = mapped_column(String(10), default="booked")  # booked / waitlist / cancelled
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    slot: Mapped[ScheduleSlot] = relationship(lazy="joined")
    profile: Mapped[Profile] = relationship(lazy="joined")


class StreakState(Base):
    __tablename__ = "streak_state"
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), primary_key=True)
    current: Mapped[int] = mapped_column(Integer, default=0)
    best: Mapped[int] = mapped_column(Integer, default=0)
    week_current: Mapped[int] = mapped_column(Integer, default=0)
    week_best: Mapped[int] = mapped_column(Integer, default=0)
    last_attendance: Mapped[Optional[date]] = mapped_column(Date)
    calculated_on: Mapped[Optional[date]] = mapped_column(Date)


class Achievement(Base):
    __tablename__ = "achievements"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(32), unique=True)
    title: Mapped[str] = mapped_column(String(80))
    title_kk: Mapped[str] = mapped_column(String(80), default="")
    description: Mapped[str] = mapped_column(String(200), default="")
    description_kk: Mapped[str] = mapped_column(String(200), default="")
    icon: Mapped[str] = mapped_column(String(32), default="emoji_events")
    sort: Mapped[int] = mapped_column(Integer, default=0)


class UserAchievement(Base):
    __tablename__ = "user_achievements"
    __table_args__ = (UniqueConstraint("profile_id", "achievement_id"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    achievement_id: Mapped[int] = mapped_column(ForeignKey("achievements.id", ondelete="CASCADE"))
    earned_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    achievement: Mapped[Achievement] = relationship(lazy="joined")


class WeightLog(Base):
    __tablename__ = "weight_logs"
    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    date: Mapped[date] = mapped_column(Date)
    weight_kg: Mapped[float] = mapped_column(Float)
    measurements: Mapped[Optional[dict[str, Any]]] = mapped_column(JSON)  # грудь/талия/бёдра/…
    note: Mapped[str] = mapped_column(String(200), default="")


class News(Base):
    __tablename__ = "news"
    id: Mapped[int] = mapped_column(primary_key=True)
    title: Mapped[str] = mapped_column(String(160))
    title_kk: Mapped[str] = mapped_column(String(160), default="", server_default="")
    body: Mapped[str] = mapped_column(Text, default="")
    body_kk: Mapped[str] = mapped_column(Text, default="", server_default="")
    kind: Mapped[str] = mapped_column(String(8), default="news", server_default="news")  # news / banner
    image_url: Mapped[Optional[str]] = mapped_column(String(300))
    link_url: Mapped[Optional[str]] = mapped_column(String(300))
    button_label: Mapped[str] = mapped_column(String(40), default="", server_default="")
    button_label_kk: Mapped[str] = mapped_column(String(40), default="", server_default="")
    sort: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    starts_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    ends_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class Notification(Base):
    __tablename__ = "notifications"
    # dedupe_key защищает от повторных напоминаний при перезапуске задач
    __table_args__ = (UniqueConstraint("user_id", "dedupe_key"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    profile_id: Mapped[Optional[int]] = mapped_column(ForeignKey("profiles.id", ondelete="SET NULL"))
    kind: Mapped[str] = mapped_column(String(24))
    title: Mapped[str] = mapped_column(String(160))
    body: Mapped[str] = mapped_column(Text, default="")
    data: Mapped[Optional[dict[str, Any]]] = mapped_column(JSON)
    dedupe_key: Mapped[Optional[str]] = mapped_column(String(120))
    read_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    push_sent: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class DeviceToken(Base):
    __tablename__ = "device_tokens"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    token: Mapped[str] = mapped_column(String(400), unique=True)
    platform: Mapped[str] = mapped_column(String(10), default="android")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class Referral(Base):
    __tablename__ = "referrals"
    id: Mapped[int] = mapped_column(primary_key=True)
    referrer_user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    referred_user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), unique=True)
    status: Mapped[str] = mapped_column(String(10), default="pending")  # pending / rewarded
    bonus_visits: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())
    rewarded_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))


class TrialRequest(Base):
    __tablename__ = "trial_requests"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    name: Mapped[str] = mapped_column(String(120))
    phone: Mapped[str] = mapped_column(String(32))
    section_id: Mapped[Optional[int]] = mapped_column(ForeignKey("sections.id", ondelete="SET NULL"))
    comment: Mapped[str] = mapped_column(String(300), default="")
    status: Mapped[str] = mapped_column(String(12), default="new")  # new / contacted / done / rejected
    source: Mapped[str] = mapped_column(String(8), default="app", server_default="app")  # app / site (s16)
    preferred_time: Mapped[str] = mapped_column(String(60), default="", server_default="")  # «будни вечером»
    lang: Mapped[str] = mapped_column(String(4), default="ru", server_default="ru")
    consent_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))  # согласие на обработку ПД (сайт)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    section: Mapped[Optional[Section]] = relationship(lazy="joined")


class Review(Base):
    """Отзыв для сайта (s16). Только реальные — их вносит зал в админке; пока нет ни одного, блока на сайте нет."""
    __tablename__ = "reviews"
    id: Mapped[int] = mapped_column(primary_key=True)
    author: Mapped[str] = mapped_column(String(80))
    caption: Mapped[str] = mapped_column(String(120), default="")  # «ходит на бокс 2 года», «мама Алихана»
    text: Mapped[str] = mapped_column(Text)
    text_kk: Mapped[str] = mapped_column(Text, default="", server_default="")
    rating: Mapped[Optional[int]] = mapped_column(Integer)  # 1–5, необязательно
    source_url: Mapped[Optional[str]] = mapped_column(String(300))  # ссылка на оригинал (2GIS, Instagram)
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    sort: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class ClassRating(Base):
    __tablename__ = "class_ratings"
    id: Mapped[int] = mapped_column(primary_key=True)
    attendance_id: Mapped[int] = mapped_column(ForeignKey("attendances.id", ondelete="CASCADE"), unique=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"))
    section_id: Mapped[int] = mapped_column(ForeignKey("sections.id", ondelete="CASCADE"))
    trainer_id: Mapped[Optional[int]] = mapped_column(ForeignKey("trainers.id", ondelete="SET NULL"))
    stars: Mapped[int] = mapped_column(Integer)
    comment: Mapped[str] = mapped_column(String(500), default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class TrainerNote(Base):
    __tablename__ = "trainer_notes"
    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    staff_id: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))
    text: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    staff: Mapped[Optional[Staff]] = relationship(lazy="joined")


class AppSetting(Base):
    __tablename__ = "settings"
    key: Mapped[str] = mapped_column(String(64), primary_key=True)
    value: Mapped[Any] = mapped_column(JSON)


class AuditLog(Base):
    """Журнал действий сотрудников (кто, что, когда) — источник аналитики s11."""
    __tablename__ = "audit_log"
    __table_args__ = (Index("ix_audit_created", "created_at"), Index("ix_audit_staff_created", "staff_id", "created_at"))
    id: Mapped[int] = mapped_column(primary_key=True)
    staff_id: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))
    action: Mapped[str] = mapped_column(String(40))
    target: Mapped[str] = mapped_column(String(60), default="")
    details: Mapped[str] = mapped_column(Text, default="")
    source: Mapped[str] = mapped_column(String(12), default="admin", server_default="admin")  # admin / staff_app
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    staff: Mapped[Optional[Staff]] = relationship(lazy="joined")


class CallMark(Base):
    """Отметка «обзвонен» в списках на обзвон (s11). kind: ending / away / trial; ref_id — профиль или заявка.
    Храним историю, в списке показываем последнюю отметку."""
    __tablename__ = "call_marks"
    __table_args__ = (Index("ix_call_marks_ref", "kind", "ref_id", "created_at"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    kind: Mapped[str] = mapped_column(String(10))
    ref_id: Mapped[int] = mapped_column(Integer)
    staff_id: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))
    note: Mapped[str] = mapped_column(String(200), default="", server_default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class OtpCode(Base):
    """Одноразовые SMS-коды (хранится только хеш)."""
    __tablename__ = "otp_codes"
    id: Mapped[int] = mapped_column(primary_key=True)
    phone: Mapped[str] = mapped_column(String(32), index=True)
    code_hash: Mapped[str] = mapped_column(String(64))
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


# ---------- ИИ-помощник (этап s3) ----------
class FoodEntry(Base):
    """Запись дневника питания. БЖУ и ккал хранятся на всю порцию (не на 100 г) — клиент правит их как есть."""
    __tablename__ = "food_entries"
    __table_args__ = (Index("ix_food_entries_profile_date", "profile_id", "date"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"))
    date: Mapped[date] = mapped_column(Date)
    meal: Mapped[str] = mapped_column(String(12))  # breakfast / lunch / dinner / snack
    name: Mapped[str] = mapped_column(String(160))
    grams: Mapped[int] = mapped_column(Integer, default=0)
    kcal: Mapped[int] = mapped_column(Integer, default=0)
    protein: Mapped[float] = mapped_column(Float, default=0)
    fat: Mapped[float] = mapped_column(Float, default=0)
    carbs: Mapped[float] = mapped_column(Float, default=0)
    source: Mapped[str] = mapped_column(String(8), default="manual")  # photo / manual
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class AiPlan(Base):
    """Сгенерированный план (тренировок или питания) — хранится целиком, чтобы тренер видел то же, что клиент."""
    __tablename__ = "ai_plans"
    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    kind: Mapped[str] = mapped_column(String(10))  # workout / nutrition
    params: Mapped[dict[str, Any]] = mapped_column(JSON, default=dict)
    content: Mapped[dict[str, Any]] = mapped_column(JSON)
    progress: Mapped[dict[str, Any]] = mapped_column(JSON, default=dict, server_default="{}")  # {"2026-10-12": [0, 2]}
    edited_by: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))  # правил тренер
    edited_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class AiChatMessage(Base):
    __tablename__ = "ai_chat_messages"
    id: Mapped[int] = mapped_column(primary_key=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    role: Mapped[str] = mapped_column(String(10))  # user / assistant
    content: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class AiUsage(Base):
    """Счётчик запросов к ИИ: одна строка на пользователя в день (лимит — на аккаунт, а не на ребёнка)."""
    __tablename__ = "ai_usage"
    __table_args__ = (UniqueConstraint("user_id", "date"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    date: Mapped[date] = mapped_column(Date)
    count: Mapped[int] = mapped_column(Integer, default=0)


# ---------- CMS (этап s9) ----------
class Equipment(Base):
    """Тренажёры и инвентарь зала — ИИ-помощник составляет планы из того, что реально есть."""
    __tablename__ = "equipment"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(120))
    name_kk: Mapped[str] = mapped_column(String(120), default="")
    photo_url: Mapped[Optional[str]] = mapped_column(String(300))
    quantity: Mapped[int] = mapped_column(Integer, default=1)
    muscle_group: Mapped[str] = mapped_column(String(80), default="")  # «ноги, ягодицы», «кардио», …
    sort: Mapped[int] = mapped_column(Integer, default=0)
    active: Mapped[bool] = mapped_column(Boolean, default=True)


# ---------- платный ИИ (этап s12) ----------
class AiSubscription(Base):
    """Подписка ИИ: одна строка на пользователя. Состояние берётся из ответа стора (Google Play / App Store),
    а не от приложения — это единственный источник истины для проверки доступа."""
    __tablename__ = "ai_subscriptions"
    __table_args__ = (UniqueConstraint("platform", "store_ref"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), unique=True)
    platform: Mapped[str] = mapped_column(String(8))  # google / apple / mock
    store_ref: Mapped[str] = mapped_column(String(600))  # purchase token (Google) / originalTransactionId (Apple)
    product_id: Mapped[str] = mapped_column(String(40))  # ai_monthly / ai_yearly
    status: Mapped[str] = mapped_column(String(10))  # active / grace / canceled / expired / refunded
    expires_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    auto_renew: Mapped[bool] = mapped_column(Boolean, default=True)
    last_tx_id: Mapped[Optional[str]] = mapped_column(String(100))
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class AiIapEvent(Base):
    """Журнал серверных уведомлений сторов (RTDN / App Store Notifications v2); event_id уникален — повтор игнорируется."""
    __tablename__ = "ai_iap_events"
    id: Mapped[int] = mapped_column(primary_key=True)
    source: Mapped[str] = mapped_column(String(8))
    event_id: Mapped[str] = mapped_column(String(100), unique=True)
    kind: Mapped[str] = mapped_column(String(60), default="")
    user_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    result: Mapped[str] = mapped_column(String(20), default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class AiCostLog(Base):
    """Каждый платный вызов провайдера: токены и стоимость (микро-USD) — для аналитики «расход vs доход ИИ»."""
    __tablename__ = "ai_cost_log"
    __table_args__ = (Index("ix_ai_cost_created", "created_at"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"), index=True)
    kind: Mapped[str] = mapped_column(String(12))  # food / workout / next / nutrition / chat
    model: Mapped[str] = mapped_column(String(60), default="")
    prompt_tokens: Mapped[int] = mapped_column(Integer, default=0)
    completion_tokens: Mapped[int] = mapped_column(Integer, default=0)
    cost_micro_usd: Mapped[int] = mapped_column(Integer, default=0)
    ok: Mapped[bool] = mapped_column(Boolean, default=True)
    free: Mapped[bool] = mapped_column(Boolean, default=False)  # пробный анализ без подписки
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class ImportBatch(Base):
    """Один применённый импорт клиентов (s13). undo хранит всё, что нужно для отката:
    id созданных пользователей/профилей/абонементов/заметок и прежние значения обновлённых."""
    __tablename__ = "import_batches"
    id: Mapped[int] = mapped_column(primary_key=True)
    staff_id: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))
    filename: Mapped[str] = mapped_column(String(200), default="")
    report: Mapped[Any] = mapped_column(JSON, default=dict)
    undo: Mapped[Any] = mapped_column(JSON, default=dict)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())
    rolled_back_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))

    staff: Mapped[Optional[Staff]] = relationship(lazy="joined")


class TgOutbox(Base):
    """Очередь Telegram-бота (s17). API кладёт сюда «событие» (status=event, chat_id пуст) в той же транзакции, что и само
    действие; бот раскладывает его по получателям (status=pending, по строке на чат) и отправляет с повторами.
    Так сбой Telegram не влияет на продажу, а откат транзакции не оставляет ложных уведомлений."""
    __tablename__ = "tg_outbox"
    __table_args__ = (Index("ix_tg_outbox_status_next", "status", "next_try_at"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    kind: Mapped[str] = mapped_column(String(20))
    status: Mapped[str] = mapped_column(String(8), default="event")  # event / fanned / pending / sent / failed
    chat_id: Mapped[Optional[int]] = mapped_column(BigInteger)
    staff_id: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))
    text: Mapped[str] = mapped_column(Text)
    markup: Mapped[Optional[Any]] = mapped_column(JSON)  # inline-кнопки: [[{"text":…, "url":…}]]
    meta: Mapped[dict] = mapped_column(JSON, default=dict, server_default="{}")  # section_id (кому из тренеров), staff_id автора
    attempts: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    next_try_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())
    error: Mapped[str] = mapped_column(String(300), default="", server_default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())
    sent_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))


# ---------- новые функции для клиентов (этап s18) ----------
class PromoCode(Base):
    """Промокод: скидка % или фиксированная сумма в тенге. plan_ids/section_ids пустые = на все тарифы.
    Использования считаются по платежам (payments.promo_id) — отдельной таблицы погашений нет."""
    __tablename__ = "promo_codes"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(32), unique=True)  # всегда в верхнем регистре
    kind: Mapped[str] = mapped_column(String(8), default="percent")  # percent / amount
    value: Mapped[int] = mapped_column(Integer)  # 1–100 (%) или тенге
    plan_ids: Mapped[list[int]] = mapped_column(ARRAY(Integer), default=list)
    section_ids: Mapped[list[int]] = mapped_column(ARRAY(Integer), default=list)
    starts_on: Mapped[Optional[date]] = mapped_column(Date)
    ends_on: Mapped[Optional[date]] = mapped_column(Date)  # включительно
    max_uses: Mapped[Optional[int]] = mapped_column(Integer)  # всего; None = без лимита
    max_uses_per_user: Mapped[Optional[int]] = mapped_column(Integer, default=1)  # на аккаунт; None = без лимита
    new_only: Mapped[bool] = mapped_column(Boolean, default=False)  # только тем, кто ещё ничего не покупал
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    note: Mapped[str] = mapped_column(String(200), default="", server_default="")  # для себя: «Instagram, октябрь»
    created_by: Mapped[Optional[int]] = mapped_column(ForeignKey("staff.id", ondelete="SET NULL"))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())


class Gift(Base):
    """Подарочный абонемент: покупатель оплачивает тариф, получатель активирует его по коду в своём приложении.
    status: pending (ждём оплату) / active (оплачен, ждёт активации) / redeemed / expired / cancelled."""
    __tablename__ = "gifts"
    __table_args__ = (Index("ix_gifts_status_exp", "status", "expires_on"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(16), unique=True)
    buyer_user_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"), index=True)
    plan_id: Mapped[Optional[int]] = mapped_column(ForeignKey("plans.id", ondelete="SET NULL"))
    plan_name: Mapped[str] = mapped_column(String(120))  # снимок: тариф могут переименовать или выключить
    amount: Mapped[int] = mapped_column(Integer)
    recipient_name: Mapped[str] = mapped_column(String(120))
    recipient_phone: Mapped[str] = mapped_column(String(32), index=True)
    message: Mapped[str] = mapped_column(String(500), default="", server_default="")
    status: Mapped[str] = mapped_column(String(10), default="pending")
    expires_on: Mapped[date] = mapped_column(Date)  # последний день активации
    redeemed_profile_id: Mapped[Optional[int]] = mapped_column(ForeignKey("profiles.id", ondelete="SET NULL"))
    membership_id: Mapped[Optional[int]] = mapped_column(ForeignKey("memberships.id", ondelete="SET NULL"))
    redeemed_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    plan: Mapped[Optional[Plan]] = relationship(lazy="joined")


class Tournament(Base):
    """Турнир в календаре соревнований (s18). Только из админки — приложение ничего не выдумывает."""
    __tablename__ = "tournaments"
    __table_args__ = (Index("ix_tournaments_date", "date"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(160))
    name_kk: Mapped[str] = mapped_column(String(160), default="", server_default="")
    date: Mapped[date] = mapped_column(Date)
    date_end: Mapped[Optional[date]] = mapped_column(Date)
    city: Mapped[str] = mapped_column(String(80), default="", server_default="")
    discipline: Mapped[str] = mapped_column(String(80), default="", server_default="")
    section_id: Mapped[Optional[int]] = mapped_column(ForeignKey("sections.id", ondelete="SET NULL"))
    link_url: Mapped[Optional[str]] = mapped_column(String(300))  # положение / страница турнира
    description: Mapped[str] = mapped_column(Text, default="", server_default="")
    description_kk: Mapped[str] = mapped_column(Text, default="", server_default="")
    apply_until: Mapped[Optional[date]] = mapped_column(Date)  # до какого дня принимаем заявки «я участвую»
    active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    section: Mapped[Optional[Section]] = relationship(lazy="joined")


class TournamentEntry(Base):
    """Участник турнира от зала. status: applied (заявка из приложения) / going (тренер подтвердил — едет) / declined."""
    __tablename__ = "tournament_entries"
    __table_args__ = (UniqueConstraint("tournament_id", "profile_id"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    tournament_id: Mapped[int] = mapped_column(ForeignKey("tournaments.id", ondelete="CASCADE"), index=True)
    profile_id: Mapped[int] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    status: Mapped[str] = mapped_column(String(10), default="applied")
    weight_class: Mapped[str] = mapped_column(String(40), default="", server_default="")
    note: Mapped[str] = mapped_column(String(300), default="", server_default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    profile: Mapped[Profile] = relationship(lazy="joined")


class TournamentResult(Base):
    """Результат бойца зала на турнире: место (1–3 — медаль, 0 — участие), категория, фото."""
    __tablename__ = "tournament_results"
    id: Mapped[int] = mapped_column(primary_key=True)
    tournament_id: Mapped[int] = mapped_column(ForeignKey("tournaments.id", ondelete="CASCADE"), index=True)
    profile_id: Mapped[Optional[int]] = mapped_column(ForeignKey("profiles.id", ondelete="SET NULL"), index=True)
    fighter_name: Mapped[str] = mapped_column(String(120))  # снимок имени: профиль могут удалить
    place: Mapped[int] = mapped_column(Integer, default=0)
    category: Mapped[str] = mapped_column(String(80), default="", server_default="")  # «до 70 кг, юниоры»
    photo_url: Mapped[Optional[str]] = mapped_column(String(300))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=_now())

    tournament: Mapped[Tournament] = relationship(lazy="joined")

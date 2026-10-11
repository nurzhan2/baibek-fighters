from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    app_env: str = "dev"
    database_url: str = "postgresql+asyncpg://baibek:baibek@127.0.0.1:5433/baibek"
    test_database_url: str = "postgresql+asyncpg://baibek:baibek@127.0.0.1:5433/baibek_test"

    jwt_secret: str = "change-me-jwt"
    qr_secret: str = "change-me-qr"
    admin_session_secret: str = "change-me-session"
    access_ttl_min: int = 30
    refresh_ttl_days: int = 60
    staff_refresh_ttl_days: int = 30  # телефон сотрудника — общий на ресепшене: раз в месяц вход заново

    sms_provider: str = "console"
    otp_dev_code: str = "0000"
    mobizon_api_key: str = ""
    mobizon_sender: str = ""

    payment_provider: str = "mock"
    fcm_service_account_file: str = ""

    # ИИ-помощник: любой OpenAI-совместимый API; без ключа функции выключены
    ai_base_url: str = "https://api.openai.com/v1"
    ai_api_key: str = ""
    ai_model: str = "gpt-4o-mini"
    ai_vision_model: str = "gpt-4o-mini"
    ai_plan_model: str = "gpt-4o"  # планы тренировок/«следующая неделя» — модель умнее, чем для еды и чата
    ai_timeout_sec: int = 60
    ai_retries: int = 2  # повторы при таймауте/сети/429/5xx
    ai_retry_backoff_sec: float = 1.0
    # цены за 1 млн токенов (USD) для моделей, которых нет в таблице app/services/ai/cost.py
    ai_price_in_per_m: float = 1.0
    ai_price_out_per_m: float = 4.0

    # Подписка ИИ через In-App Purchase (s12). Пусто = проверка соответствующего стора недоступна (503 iap_not_configured)
    iap_allow_mock: bool | None = None  # platform=mock в /ai/subscription/verify; по умолчанию только в dev
    iap_webhook_token: str = ""  # секрет в URL push-подписки Pub/Sub: /webhooks/google-play?token=…
    google_play_package: str = "kz.baibekfighters.app"
    google_play_service_account_file: str = ""
    apple_bundle_id: str = "kz.baibekfighters.app"
    apple_root_ca_files: str = ""  # PEM/DER корневых сертификатов Apple (AppleRootCA-G3), через запятую
    apple_issuer_id: str = ""  # App Store Server API (необязательно: статус можно взять из подписанной транзакции)
    apple_key_id: str = ""
    apple_private_key_file: str = ""
    apple_environment: str = "production"  # production | sandbox (для запросов к Server API)

    upload_dir: str = "uploads"
    public_base_url: str = "http://localhost:8000"
    scheduler_enabled: bool = True
    # через запятую; в dev по умолчанию «*» (flutter web на случайном порту)
    cors_origins: str = "*"

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    # лимиты OTP: в dev выключены (код 0000, тесты и сидинг дёргают вход часто), в проде включены
    otp_rate_limit: bool | None = None

    @property
    def mock_iap_on(self) -> bool:
        return self.is_dev if self.iap_allow_mock is None else self.iap_allow_mock

    @property
    def is_dev(self) -> bool:
        return self.app_env == "dev"

    @property
    def otp_limits_on(self) -> bool:
        return (not self.is_dev) if self.otp_rate_limit is None else self.otp_rate_limit

    def insecure_defaults(self) -> list[str]:
        """Секреты, оставшиеся «change-me»: в проде с ними нельзя стартовать (токены подделываются тривиально)."""
        bad = []
        for name in ("jwt_secret", "qr_secret", "admin_session_secret"):
            v = getattr(self, name)
            if v.startswith("change-me") or len(v) < 24:
                bad.append(name.upper())
        return bad


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()

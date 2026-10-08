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
    ai_timeout_sec: int = 60

    upload_dir: str = "uploads"
    public_base_url: str = "http://localhost:8000"
    scheduler_enabled: bool = True
    # через запятую; в dev по умолчанию «*» (flutter web на случайном порту)
    cors_origins: str = "*"

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def is_dev(self) -> bool:
        return self.app_env == "dev"


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()

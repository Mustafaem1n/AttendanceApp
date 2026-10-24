from functools import lru_cache
from typing import Self

from pydantic import Field, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

_DEV_JWT_SECRET = "dev-only-insecure-jwt-secret-change-me"  # noqa: S105


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "Yoklama API"
    environment: str = "development"
    api_v1_prefix: str = "/api/v1"

    database_url: str = "postgresql+asyncpg://yoklama:yoklama@localhost:5432/yoklama"
    # Tek API süreci için: en fazla db_pool_size + db_max_overflow bağlantı (PostgreSQL
    # varsayılanı max_connections=100).
    db_pool_size: int = 10
    db_max_overflow: int = 20

    jwt_secret: str = Field(default=_DEV_JWT_SECRET, min_length=32)
    access_token_minutes: int = 15
    refresh_token_days: int = 30

    cors_origins: list[str] = ["http://localhost:8080"]

    # Ders programı eşleştirmesi bu saat dilimine göre yapılır (FR-102).
    timezone: str = "Europe/Istanbul"

    # Süresi dolan yoklama oturumlarını kapatan arka plan görevinin aralığı (sn).
    session_sweep_seconds: int = 15

    # Günlük temizlik: okutma denemeleri ve bildirim kayıtları bu süreden sonra silinir
    # (bir akademik yıl + pay). Yoklama kayıtları silinmez.
    log_retention_days: int = Field(default=400, ge=30)
    cleanup_interval_hours: float = 24

    # Rate limit (NFR-06). Girişte yalnızca başarısız denemeler sayılır.
    rate_limit_window_seconds: int = 300
    login_limit_per_identifier: int = 10
    # Kampüs ağında binlerce öğrenci aynı IP'yi paylaşabilir → geniş tutulur.
    login_limit_per_ip: int = 200
    scan_limit_per_user: int = 20  # pencere: 60 sn
    # Dönem başında bir sınıf aynı NAT arkasından kayıt olabilir → geniş tutulur.
    register_limit_per_ip: int = 100
    # Her talep öğretmenlere/super admin'e yeniden bildirim gönderir → bildirim taşkını önlenir.
    device_request_limit_per_user: int = 5

    # Firebase servis hesabı JSON dosyasının yolu. Boşsa push bildirimleri atlanır
    # (notifications_log'a "skipped" yazılır); uygulama yine çalışır.
    firebase_credentials: str | None = None

    @model_validator(mode="after")
    def _require_real_secret_in_production(self) -> Self:
        if self.environment == "production" and self.jwt_secret == _DEV_JWT_SECRET:
            raise ValueError("Üretimde JWT_SECRET ayarlanmalı")
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()

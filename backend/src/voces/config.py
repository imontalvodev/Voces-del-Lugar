from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

_DEV_SECRET = "dev-only-change-me"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    voces_env: str = "development"
    database_url: str = "postgresql+psycopg://voces:voces@localhost:5433/voces"
    jwt_secret: str = _DEV_SECRET
    jwt_ttl_days: int = 7
    media_root: Path = Path("./data/media")
    max_audio_bytes: int = 25 * 1024 * 1024
    # Espacio de audio por cuenta: unas 40 grabaciones de las más largas.
    max_user_bytes: int = 1024 * 1024 * 1024
    cors_origins: str = "*"
    # Lo que pasa el filtro se publica sin esperar a nadie.
    auto_publish: bool = True
    # Avisos push. Sin VAPID, los Web Push van sin firmar; sin APNs, iOS no recibe.
    vapid_private_key: str | None = None
    vapid_subject: str = "mailto:hola@vocesdellugar.org"
    apns_key_path: str | None = None
    apns_key_id: str | None = None
    apns_team_id: str | None = None
    apns_topic: str = "dev.vocesdellugar.voces"
    apns_sandbox: bool = False
    # Correo saliente. Sin smtp_host, fuera de producción el mensaje va al log.
    smtp_host: str | None = None
    smtp_port: int = 587
    smtp_user: str | None = None
    smtp_password: str | None = None
    smtp_starttls: bool = True
    mail_from: str = "Voces del Lugar <no-responder@vocesdellugar.org>"

    def check_production(self) -> None:
        if self.voces_env != "production":
            return
        if self.jwt_secret == _DEV_SECRET or len(self.jwt_secret) < 32:
            raise ValueError("El secreto JWT de producción no vale")
        origins = [item.strip() for item in self.cors_origins.split(",") if item.strip()]
        if not origins or "*" in origins:
            raise ValueError("CORS de producción no vale")


@lru_cache
def get_settings() -> Settings:
    settings = Settings()
    settings.check_production()
    return settings

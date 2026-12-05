from functools import lru_cache

from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

PRODUCTION_ENVIRONMENTS = frozenset({"production", "prod"})
DEMO_PROJECT_ID = "demo-arttaste"
ALLOWED_EMULATOR_HOSTS = frozenset({"localhost", "127.0.0.1", "::1"})


def _validate_emulator_host(value: str, field_name: str) -> None:
    """Require a loopback host with an explicit port."""
    raw = value.strip()
    if raw.startswith("["):
        closing = raw.find("]")
        if closing == -1:
            raise ValueError(f"{field_name} must be a valid bracketed IPv6 host")
        hostname = raw[1:closing]
        remainder = raw[closing + 1 :]
        if not remainder.startswith(":") or remainder.count(":") != 1:
            raise ValueError(f"{field_name} must include exactly one port")
        port_text = remainder[1:]
    else:
        if raw.count(":") != 1:
            raise ValueError(f"{field_name} must be host:port")
        hostname, port_text = raw.rsplit(":", 1)

    if hostname.strip().lower() not in ALLOWED_EMULATOR_HOSTS:
        raise ValueError(
            f"{field_name} must use localhost, 127.0.0.1, or ::1"
        )
    if not port_text.isdigit() or not 1 <= int(port_text) <= 65535:
        raise ValueError(f"{field_name} must have a valid port")


class Settings(BaseSettings):
    """Runtime configuration for the recommendation service.

    Values can be overridden with ARTTASTE_* environment variables or a local
    .env file. Secrets must never be committed.
    """

    app_name: str = "ArtTaste Recommendation API"
    environment: str = "development"
    firebase_project_id: str | None = None
    enable_preview: bool = False
    firebase_emulator_mode: bool = False
    firebase_auth_emulator_host: str | None = None
    firestore_emulator_host: str | None = None
    cors_origins: list[str] = []

    model_config = SettingsConfigDict(
        env_file=".env",
        env_prefix="ARTTASTE_",
        extra="ignore",
    )

    @field_validator("environment", mode="before")
    @classmethod
    def normalize_environment(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip().lower()
        return value

    @model_validator(mode="after")
    def validate_environment(self) -> "Settings":
        if self.environment in PRODUCTION_ENVIRONMENTS:
            if self.enable_preview:
                raise ValueError(
                    "ARTTASTE_ENABLE_PREVIEW must be false in production"
                )
            if self.firebase_emulator_mode:
                raise ValueError(
                    "Firebase Emulator mode is not allowed in production"
                )

        if self.firebase_emulator_mode:
            if self.environment not in {"development", "test"}:
                raise ValueError(
                    "Firebase Emulator mode requires environment development or test"
                )
            if self.firebase_project_id != DEMO_PROJECT_ID:
                raise ValueError(
                    f"Firebase Emulator mode requires project {DEMO_PROJECT_ID}"
                )
            if not self.firebase_auth_emulator_host:
                raise ValueError(
                    "ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST is required in Emulator mode"
                )
            if not self.firestore_emulator_host:
                raise ValueError(
                    "ARTTASTE_FIRESTORE_EMULATOR_HOST is required in Emulator mode"
                )
            _validate_emulator_host(
                self.firebase_auth_emulator_host,
                "ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST",
            )
            _validate_emulator_host(
                self.firestore_emulator_host,
                "ARTTASTE_FIRESTORE_EMULATOR_HOST",
            )

        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()

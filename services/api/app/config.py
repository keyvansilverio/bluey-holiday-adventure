"""Application settings loaded from environment variables with security validation."""

import json
from functools import lru_cache
from typing import Annotated

from pydantic import Field, field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict

_DEFAULT_DEV_JWT_SECRET = "bluey-dev-insecure-secret-change-in-prod"  # nosec B105
_ALLOWED_JWT_ALGORITHMS = {"HS256", "HS384", "HS512"}


def _parse_str_list(value: object) -> list[str]:
    if isinstance(value, str):
        stripped = value.strip()
        if not stripped:
            return []
        if stripped.startswith("["):
            parsed = json.loads(stripped)
            if isinstance(parsed, list):
                return [str(item).strip() for item in parsed if str(item).strip()]
        return [item.strip() for item in stripped.split(",") if item.strip()]
    if isinstance(value, list):
        return [str(item).strip() for item in value if str(item).strip()]
    return []


class Settings(BaseSettings):
    """Application settings with production security guardrails."""

    app_name: str = "Bluey Holiday Adventure API"
    app_env: str = "development"
    log_level: str = "INFO"
    database_url: str = "sqlite:///./bluey_dev.db"

    jwt_secret_key: str = _DEFAULT_DEV_JWT_SECRET
    jwt_algorithm: str = "HS256"
    jwt_expire_minutes: int = 60 * 24 * 90  # 90 days for family guest devices
    jwt_issuer: str = "bluey-adventure-api"
    jwt_audience: str = "bluey-adventure-client"

    # CORS, Hosts, and HTTP Hardening
    cors_allowed_origins: Annotated[list[str], NoDecode] = Field(
        default_factory=lambda: ["http://localhost:3000", "http://127.0.0.1:3000"]
    )
    cors_origins: str = ""
    trusted_hosts: Annotated[list[str], NoDecode] = Field(default_factory=lambda: ["*"])
    enable_api_docs: bool | None = None
    trust_proxy_headers: bool = False
    max_request_body_bytes: int = 1_048_576  # 1 MiB

    # Rate Limiting
    rate_limit_enabled: bool = True
    rate_limit_default_per_minute: int = 120
    rate_limit_auth_per_minute: int = 20

    auto_create_tables: bool = True

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @field_validator("cors_allowed_origins", "trusted_hosts", mode="before")
    @classmethod
    def _parse_csv_or_list(cls, value: object) -> list[str]:
        return _parse_str_list(value)

    @property
    def is_production(self) -> bool:
        return self.app_env.strip().lower() not in {"development", "dev", "test", "testing"}

    @property
    def docs_enabled(self) -> bool:
        if self.enable_api_docs is not None:
            return self.enable_api_docs
        return not self.is_production

    @model_validator(mode="after")
    def _validate_security_settings(self) -> "Settings":
        if "cors_allowed_origins" not in self.model_fields_set and self.cors_origins.strip():
            self.cors_allowed_origins = _parse_str_list(self.cors_origins)

        if self.jwt_algorithm not in _ALLOWED_JWT_ALGORITHMS:
            raise ValueError(f"Disallowed JWT algorithm: {self.jwt_algorithm}")
        if self.jwt_expire_minutes <= 0:
            raise ValueError("jwt_expire_minutes must be positive.")
        if self.max_request_body_bytes < 1024:
            raise ValueError("max_request_body_bytes must be >= 1024 bytes.")

        if self.is_production:
            secret = self.jwt_secret_key.strip()
            if secret == _DEFAULT_DEV_JWT_SECRET or len(secret) < 32:
                raise ValueError(
                    "Insecure JWT_SECRET_KEY for non-development environment (minimum 32 characters)."
                )
            if "*" in self.cors_allowed_origins:
                raise ValueError("CORS_ALLOWED_ORIGINS cannot contain wildcard '*' outside development.")
        return self


@lru_cache
def get_settings() -> Settings:
    """Return cached application settings."""
    return Settings()

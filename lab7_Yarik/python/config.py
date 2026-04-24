from pathlib import Path
from typing import ClassVar

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    XE_QUERY: ClassVar[str] = """
SELECT
    event_data,
    file_name
FROM sys.fn_xe_file_target_read_file(
    %s,
    DEFAULT,
    DEFAULT,
    DEFAULT
);
"""

    mssql_host: str = Field(default="sql1", description="Хост SQL Server в Docker-сети")
    mssql_port: int = Field(default=1433, ge=1, le=65535)
    mssql_user: str = Field(default="sa")
    mssql_password: str
    mssql_database: str = Field(default="master")

    xe_file_pattern: str = Field(
        default=r"/var/opt/mssql/xel/deadlock_session*.xel",
        description="Шаблон пути на стороне SQL Server для fn_xe_file_target_read_file",
    )

    poll_interval_seconds: float = Field(default=30.0, ge=1.0)
    state_file: Path = Field(
        default=Path("/data/deadlock_state.json"),
        description="Файл с хешами уже обработанных событий",
    )

    smtp_host: str = Field(default="mailhog")
    smtp_port: int = Field(default=1025, ge=1, le=65535)
    smtp_user: str | None = Field(default=None)
    smtp_password: str | None = Field(default=None)
    smtp_use_tls: bool = Field(default=False)

    email_from: str = Field(default="deadlocks@lab.local")
    email_to: str = Field(default="alerts@lab.local")
    email_subject: str = Field(default="Обнаружен deadlock в SQL Server")

    @field_validator("smtp_user", "smtp_password", mode="before")
    @classmethod
    def blank_strings_to_none(cls, v: object) -> str | None:
        if v is None or v == "":
            return None
        return str(v)

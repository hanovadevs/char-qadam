"""Pydantic schemas for user profile endpoints."""
from __future__ import annotations

from pydantic import BaseModel, Field, field_validator


class PasswordInput(BaseModel):
    @field_validator("password", "new_password", check_fields=False)
    @classmethod
    def validate_password_bytes(cls, value):
        if value is not None and len(value.encode("utf-8")) > 72:
            raise ValueError("Password must be at most 72 UTF-8 bytes")
        return value


class PatchUserIn(PasswordInput):
    """Body for PATCH /users/me.

    All fields are optional — only supplied fields are updated.
    Email is intentionally excluded: it is the identity key and
    cannot be changed without a separate verification flow.
    """
    country: str | None = Field(default=None, max_length=2, description="ISO 3166-1 alpha-2 country code.")
    timezone: str | None = Field(default=None, max_length=64, description="IANA timezone string, e.g. 'Asia/Karachi'.")
    leaderboard_visible: bool | None = None
    display_name: str | None = Field(default=None, min_length=1, max_length=50)
    password: str | None = Field(default=None, min_length=8, max_length=128, description="New password (min 8 chars). Stored as bcrypt hash.")

    @field_validator('display_name', mode='before')
    @classmethod
    def normalize_display_name(cls, value):
        if isinstance(value, str):
            value = value.strip()
            if any(ord(char) < 32 or 127 <= ord(char) <= 159 or char in '\u2028\u2029' for char in value):
                raise ValueError('Display name must be on a single line')
        return value

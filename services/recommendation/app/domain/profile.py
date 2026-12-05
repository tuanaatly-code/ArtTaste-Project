"""Backend representation of the user's recommendation preferences."""

from __future__ import annotations

from pydantic import BaseModel, ConfigDict, Field

from app.domain.recommendation import ArtworkType, Preferences


class UserProfile(BaseModel):
    model_config = ConfigDict(populate_by_name=True, extra="ignore")

    preferences: Preferences = Field(default_factory=Preferences)
    excluded_types: list[ArtworkType] = Field(
        default_factory=list,
        alias="excludedTypes",
    )

"""Typed recommendation inputs and outputs.

The scoring engine is intentionally independent of FastAPI and Firebase. The
models use the same preference and artwork vocabulary as the Firestore schema.
"""

from __future__ import annotations

from datetime import datetime, timezone
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

Movement = Literal[
    "impressionism",
    "post_impressionism",
    "surrealism",
    "cubism",
    "expressionism",
    "abstract_art",
    "baroque",
    "renaissance",
    "contemporary_art",
]

ArtworkType = Literal[
    "painting",
    "photography",
    "sculpture",
    "digital_art",
    "drawing",
    "printmaking",
]

Color = Literal["warm", "cool", "pastel", "dark", "neutral"]

Theme = Literal[
    "nature",
    "portrait",
    "architecture",
    "landscape",
    "abstract",
    "mythology",
    "everyday_life",
]

Period = Literal["renaissance", "baroque", "19th_century", "modern", "contemporary"]


class Preferences(BaseModel):
    """The five preference dimensions selected during onboarding."""

    model_config = ConfigDict(populate_by_name=True, extra="forbid")

    movements: list[Movement] = Field(default_factory=list)
    artwork_types: list[ArtworkType] = Field(
        default_factory=list,
        alias="artworkTypes",
    )
    colors: list[Color] = Field(default_factory=list)
    themes: list[Theme] = Field(default_factory=list)
    periods: list[Period] = Field(default_factory=list)
    version: int = 1


class Artwork(BaseModel):
    """The catalog fields needed by the content scorer."""

    model_config = ConfigDict(populate_by_name=True, extra="ignore")

    artwork_id: str = Field(alias="artworkId")
    title: str
    artist: str
    artist_id: str = Field(alias="artistId")
    artwork_type: ArtworkType = Field(alias="artworkType")
    art_movement: Movement | None = Field(default=None, alias="artMovement")
    colors: list[Color] = Field(default_factory=list)
    themes: list[Theme] = Field(default_factory=list)
    historical_period: Period | None = Field(default=None, alias="historicalPeriod")


class RecommendationRequest(BaseModel):
    """Request body for the stateless Phase 5.2 content preview."""

    model_config = ConfigDict(populate_by_name=True, extra="forbid")

    preferences: Preferences = Field(default_factory=Preferences)
    excluded_types: list[ArtworkType] = Field(
        default_factory=list,
        alias="excludedTypes",
    )
    limit: int = Field(default=20, ge=1, le=30)


class RecommendationItem(BaseModel):
    """One ranked artwork with an evidence-based explanation."""

    model_config = ConfigDict(populate_by_name=True)

    artwork_id: str = Field(alias="artworkId")
    score: float
    matched_categories: list[str] = Field(alias="matchedCategories")
    explanation: str
    fallback: bool = False


class RecommendationResponse(BaseModel):
    """Ranked response returned by the content recommendation service."""

    model_config = ConfigDict(populate_by_name=True)

    items: list[RecommendationItem]
    candidate_count: int = Field(alias="candidateCount")
    excluded_count: int = Field(alias="excludedCount")
    fallback_used: bool = Field(alias="fallbackUsed")
    generated_at: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc),
        alias="generatedAt",
    )

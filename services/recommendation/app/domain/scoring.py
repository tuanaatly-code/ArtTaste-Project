"""Deterministic content-based recommendation scoring.

The scorer is pure Python and is not coupled to FastAPI or Firestore. It uses
only metadata that is actually present on the artwork and user preferences.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Iterable, Sequence

from app.domain.recommendation import (
    Artwork,
    Preferences,
    RecommendationItem,
    RecommendationResponse,
)

CATEGORY_ORDER = ("movements", "artworkTypes", "colors", "themes", "periods")
SCALAR_CATEGORIES = frozenset({"movements", "artworkTypes", "periods"})
CATEGORY_LABELS = {
    "movements": "movement",
    "artworkTypes": "type",
    "colors": "color",
    "themes": "theme",
    "periods": "period",
}


@dataclass(frozen=True)
class ScoringWeights:
    """Content weights over the categories the user actually selected."""

    movements: float = 0.32
    artwork_types: float = 0.25
    colors: float = 0.18
    themes: float = 0.15
    periods: float = 0.10

    def __post_init__(self) -> None:
        values = (
            self.movements,
            self.artwork_types,
            self.colors,
            self.themes,
            self.periods,
        )
        if any(value < 0 for value in values):
            raise ValueError("scoring weights must not be negative")
        if sum(values) <= 0:
            raise ValueError("at least one scoring weight must be positive")

    def for_category(self, category: str) -> float:
        return {
            "movements": self.movements,
            "artworkTypes": self.artwork_types,
            "colors": self.colors,
            "themes": self.themes,
            "periods": self.periods,
        }[category]


DEFAULT_WEIGHTS = ScoringWeights()
DEFAULT_MAX_PER_ARTIST = 2


@dataclass(frozen=True)
class ScoredCandidate:
    artwork: Artwork
    score: float
    matched_categories: tuple[str, ...]
    explanation: str
    preferred_type: bool = False
    liked_similarity: float = 0.0


def _liked_similarity(
    artwork: Artwork,
    liked_artworks: Sequence[Artwork],
) -> float:
    """Small secondary signal from explicitly liked works.

    Cross-media likeness is deliberately ignored: liking a painting portrait
    must not boost photography or printmaking portraits. A candidate must
    share the liked work's artwork type and at least one theme or movement.
    """
    best = 0.0
    for liked in liked_artworks:
        if liked.artwork_id == artwork.artwork_id:
            continue
        if liked.artwork_type != artwork.artwork_type:
            continue

        shared_themes = set(artwork.themes) & set(liked.themes)
        shared_movement = (
            artwork.art_movement is not None
            and artwork.art_movement == liked.art_movement
        )
        if not shared_themes and not shared_movement:
            continue

        similarity = 0.45
        similarity += 0.25 if shared_themes else 0.0
        similarity += 0.20 if shared_movement else 0.0
        best = max(best, min(1.0, similarity))
    return best


def _preference_values(preferences: Preferences, category: str) -> list[str]:
    values = {
        "movements": preferences.movements,
        "artworkTypes": preferences.artwork_types,
        "colors": preferences.colors,
        "themes": preferences.themes,
        "periods": preferences.periods,
    }[category]
    return list(dict.fromkeys(values))


def _artwork_values(artwork: Artwork, category: str) -> list[str]:
    if category == "movements":
        return [artwork.art_movement] if artwork.art_movement is not None else []
    if category == "artworkTypes":
        return [artwork.artwork_type]
    if category == "colors":
        return list(artwork.colors)
    if category == "themes":
        return list(artwork.themes)
    if category == "periods":
        return (
            [artwork.historical_period]
            if artwork.historical_period is not None
            else []
        )
    raise ValueError(f"unknown preference category: {category}")


def _category_match(
    preferences: Preferences,
    artwork: Artwork,
    category: str,
) -> tuple[float, tuple[str, ...]] | None:
    """Return (match score, matched values), or None if the category is inactive.

    A category is inactive only when the user did not select a value for it.
    If the user selected a value but the artwork has no metadata for that
    category, the category contributes zero rather than disappearing from the
    denominator. Otherwise missing metadata would inflate the remaining score.
    """
    preferred = _preference_values(preferences, category)
    if not preferred:
        return None

    available = _artwork_values(artwork, category)
    if not available:
        return 0.0, ()

    available_set = set(available)
    matched = tuple(value for value in preferred if value in available_set)
    if category in SCALAR_CATEGORIES:
        score = 1.0 if matched else 0.0
    else:
        score = len(matched) / len(set(preferred))
    return score, matched


def _explanation(matches: dict[str, tuple[str, ...]]) -> str:
    parts = []
    for category in CATEGORY_ORDER:
        values = matches.get(category, ())
        if values:
            parts.append(f"{CATEGORY_LABELS[category]}: {', '.join(values)}")
    return "Matches " + "; ".join(parts)


def score_artwork(
    artwork: Artwork,
    preferences: Preferences,
    *,
    weights: ScoringWeights = DEFAULT_WEIGHTS,
    liked_artworks: Sequence[Artwork] = (),
) -> ScoredCandidate:
    """Score one artwork, excluding categories that are empty or unavailable."""
    weighted_sum = 0.0
    active_weight = 0.0
    matches: dict[str, tuple[str, ...]] = {}

    for category in CATEGORY_ORDER:
        category_match = _category_match(preferences, artwork, category)
        if category_match is None:
            continue
        weight = weights.for_category(category)
        if weight <= 0:
            continue
        match_score, matched_values = category_match
        active_weight += weight
        weighted_sum += weight * match_score
        if matched_values:
            matches[category] = matched_values

    score = weighted_sum / active_weight if active_weight > 0 else 0.0
    liked_similarity = _liked_similarity(artwork, liked_artworks)
    # A liked work is a secondary signal only. It may refine an already
    # preference-relevant candidate, but cannot create relevance by itself.
    if score > 0 and liked_similarity > 0:
        score = min(1.0, score + 0.06 * liked_similarity)

    matched_categories = tuple(
        category for category in CATEGORY_ORDER if category in matches
    )
    if matched_categories:
        explanation = _explanation(matches)
    elif active_weight > 0:
        explanation = (
            "No selected preference matched this artwork's available metadata."
        )
    else:
        explanation = (
            "The selected preference metadata is not available for this artwork."
        )
    if liked_similarity > 0 and score > 0:
        explanation += "; similar to a work you liked"

    return ScoredCandidate(
        artwork=artwork,
        score=score,
        matched_categories=matched_categories,
        explanation=explanation,
        preferred_type=bool(preferences.artwork_types)
        and artwork.artwork_type in set(preferences.artwork_types),
        liked_similarity=liked_similarity,
    )


def _deduplicate(artworks: Iterable[Artwork]) -> list[Artwork]:
    unique: dict[str, Artwork] = {}
    for artwork in artworks:
        unique.setdefault(artwork.artwork_id, artwork)
    return list(unique.values())


def _rank(
    candidates: Sequence[ScoredCandidate],
    *,
    limit: int,
    max_per_artist: int,
    artist_counts: dict[str, int] | None = None,
) -> list[ScoredCandidate]:
    ordered = sorted(
        candidates,
        key=lambda candidate: (
            0 if candidate.preferred_type else 1,
            -candidate.score,
            candidate.artwork.artist_id,
            candidate.artwork.title,
            candidate.artwork.artwork_id,
        ),
    )
    selected: list[ScoredCandidate] = []
    deferred: list[ScoredCandidate] = []
    counts = artist_counts if artist_counts is not None else {}

    for candidate in ordered:
        artist_id = candidate.artwork.artist_id
        if counts.get(artist_id, 0) < max_per_artist:
            selected.append(candidate)
            counts[artist_id] = counts.get(artist_id, 0) + 1
        else:
            deferred.append(candidate)
        if len(selected) == limit:
            return selected

    # If the catalog has fewer eligible artists than the requested limit, fill
    # from the deferred list only after all other alternatives have been used.
    for candidate in deferred:
        if len(selected) == limit:
            break
        selected.append(candidate)
    return selected


def _fallback_order(candidates: Sequence[Artwork]) -> list[Artwork]:
    return sorted(
        candidates,
        key=lambda artwork: (
            artwork.artist_id,
            artwork.title,
            artwork.artwork_id,
        ),
    )


def _fallback_candidate(artwork: Artwork, preferences: Preferences) -> ScoredCandidate:
    if not any(_preference_values(preferences, category) for category in CATEGORY_ORDER):
        explanation = (
            "No preferences selected; showing a diverse discovery selection."
        )
    else:
        explanation = (
            "No selected preference metadata matched; "
            "showing a diverse discovery selection."
        )
    return ScoredCandidate(
        artwork=artwork,
        score=0.0,
        matched_categories=(),
        explanation=explanation,
        preferred_type=bool(preferences.artwork_types)
        and artwork.artwork_type in set(preferences.artwork_types),
    )


def _to_item(candidate: ScoredCandidate) -> RecommendationItem:
    return RecommendationItem(
        artwork_id=candidate.artwork.artwork_id,
        score=candidate.score,
        matched_categories=list(candidate.matched_categories),
        explanation=candidate.explanation,
        fallback=candidate.score == 0.0,
    )


def recommend(
    artworks: Iterable[Artwork],
    preferences: Preferences,
    *,
    excluded_types: Sequence[str] = (),
    liked_artwork_ids: set[str] | None = None,
    limit: int = 20,
    weights: ScoringWeights = DEFAULT_WEIGHTS,
    max_per_artist: int = DEFAULT_MAX_PER_ARTIST,
) -> RecommendationResponse:
    """Rank a catalog with deterministic content scoring and diversity."""
    if limit < 1:
        raise ValueError("limit must be at least 1")
    if max_per_artist < 1:
        raise ValueError("max_per_artist must be at least 1")

    unique_artworks = _deduplicate(artworks)
    excluded_set = set(excluded_types)
    candidates = [
        artwork
        for artwork in unique_artworks
        if artwork.artwork_type not in excluded_set
    ]
    excluded_count = len(unique_artworks) - len(candidates)
    liked_ids = liked_artwork_ids or set()
    liked_artworks = [
        artwork for artwork in unique_artworks if artwork.artwork_id in liked_ids
    ]

    if not candidates:
        return RecommendationResponse(
            items=[],
            candidate_count=0,
            excluded_count=excluded_count,
            fallback_used=False,
        )

    scored = [
        score_artwork(
            artwork,
            preferences,
            weights=weights,
            liked_artworks=liked_artworks,
        )
        for artwork in candidates
    ]
    positive = [candidate for candidate in scored if candidate.score > 0]
    selected: list[ScoredCandidate] = []
    fallback_used = False
    artist_counts: dict[str, int] = {}

    if positive:
        selected = _rank(
            positive,
            limit=limit,
            max_per_artist=max_per_artist,
            artist_counts=artist_counts,
        )
        if len(selected) < limit:
            selected_ids = {
                candidate.artwork.artwork_id for candidate in selected
            }
            remaining = [
                candidate
                for candidate in scored
                if candidate.artwork.artwork_id not in selected_ids
            ]
            remaining_positive = [
                candidate for candidate in remaining if candidate.score > 0
            ]
            additions = _rank(
                remaining_positive,
                limit=limit - len(selected),
                max_per_artist=max_per_artist,
                artist_counts=artist_counts,
            )
            selected.extend(additions)

            if len(selected) < limit:
                fallback = [
                    _fallback_candidate(candidate, preferences)
                    for candidate in _fallback_order(
                        [
                            candidate.artwork
                            for candidate in remaining
                            if candidate.score == 0
                        ]
                    )
                ]
                fallback_additions = _rank(
                    fallback,
                    limit=limit - len(selected),
                    max_per_artist=max_per_artist,
                    artist_counts=artist_counts,
                )
                selected.extend(fallback_additions)
                fallback_used = bool(fallback_additions)

    if not selected:
        fallback = [
            _fallback_candidate(artwork, preferences)
            for artwork in _fallback_order(candidates)
        ]
        selected = _rank(
            fallback,
            limit=limit,
            max_per_artist=max_per_artist,
            artist_counts=artist_counts,
        )
        fallback_used = bool(selected)

    return RecommendationResponse(
        items=[_to_item(candidate) for candidate in selected],
        candidate_count=len(candidates),
        excluded_count=excluded_count,
        fallback_used=fallback_used,
    )

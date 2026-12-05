"""Recommendation routes: authenticated production flow and dev preview."""

from __future__ import annotations

import logging
from functools import lru_cache

from fastapi import APIRouter, Depends, HTTPException, Query, status
from google.api_core.exceptions import GoogleAPICallError, RetryError
from google.auth.exceptions import DefaultCredentialsError, TransportError

from app.core.config import Settings, get_settings
from app.core.firebase import FirebaseConfigurationError, get_authenticated_uid
from app.domain.profile import UserProfile
from app.domain.recommendation import (
    Preferences,
    RecommendationRequest,
    RecommendationResponse,
)
from app.domain.scoring import recommend
from app.repositories.catalog_repository import (
    CachedCatalogRepository,
    CatalogDataError,
    CatalogRepository,
    FirestoreArtworkCatalog,
    JsonArtworkCatalog,
)
from app.repositories.interaction_repository import (
    FirestoreInteractionRepository,
    InteractionRepository,
)
from app.repositories.profile_repository import (
    FirestoreProfileRepository,
    ProfileRepository,
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/v1", tags=["recommendations"])
DEPENDENCY_FAILURES = (
    GoogleAPICallError,
    RetryError,
    TransportError,
    OSError,
    FirebaseConfigurationError,
    DefaultCredentialsError,
)


def _unavailable(operation: str, exc: Exception) -> None:
    logger.exception("Recommendation dependency failed during %s", operation)
    raise HTTPException(
        status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        detail="Recommendation dependencies are temporarily unavailable",
    ) from exc


def get_preview_catalog_repository() -> CatalogRepository:
    return JsonArtworkCatalog()


@lru_cache(maxsize=1)
def _shared_catalog_repository() -> CatalogRepository:
    """Create one process-wide catalog cache.

    A cache created per request would never observe a repeat read.
    """
    return CachedCatalogRepository(FirestoreArtworkCatalog())


def get_profile_repository(
    _uid: str = Depends(get_authenticated_uid),
) -> ProfileRepository:
    try:
        return FirestoreProfileRepository()
    except DEPENDENCY_FAILURES as exc:
        _unavailable("profile repository initialization", exc)


def get_firestore_catalog_repository(
    _uid: str = Depends(get_authenticated_uid),
) -> CatalogRepository:
    try:
        return _shared_catalog_repository()
    except DEPENDENCY_FAILURES as exc:
        _unavailable("catalog repository initialization", exc)


def get_interaction_repository(
    _uid: str = Depends(get_authenticated_uid),
) -> InteractionRepository:
    try:
        return FirestoreInteractionRepository()
    except DEPENDENCY_FAILURES as exc:
        _unavailable("interaction repository initialization", exc)


# Keep the old name for preview tests and callers.
get_catalog_repository = get_preview_catalog_repository


@router.get(
    "/recommendations",
    response_model=RecommendationResponse,
    summary="Get authenticated content recommendations",
)
def get_recommendations(
    uid: str = Depends(get_authenticated_uid),
    profile_repository: ProfileRepository = Depends(get_profile_repository),
    catalog: CatalogRepository = Depends(get_firestore_catalog_repository),
    interactions: InteractionRepository = Depends(get_interaction_repository),
    limit: int = Query(default=20, ge=1, le=30),
) -> RecommendationResponse:
    """Recommend from the authenticated user's Firestore profile and catalog."""
    try:
        profile: UserProfile | None = profile_repository.get_profile(uid)
        preferences = profile.preferences if profile is not None else Preferences()
        excluded_types = profile.excluded_types if profile is not None else []

        disliked_ids = interactions.list_disliked_artwork_ids(uid)
        liked_ids = interactions.list_liked_artwork_ids(uid)
        candidates = [
            artwork
            for artwork in catalog.list_artworks()
            if artwork.artwork_id not in disliked_ids
        ]
    except CatalogDataError as exc:
        _unavailable("catalog data validation", exc)
    except DEPENDENCY_FAILURES as exc:
        _unavailable("recommendation data loading", exc)

    return recommend(
        candidates,
        preferences,
        excluded_types=excluded_types,
        liked_artwork_ids=liked_ids,
        limit=limit,
    )


@router.post(
    "/recommendations/preview",
    response_model=RecommendationResponse,
    summary="Preview content-based recommendations (development only)",
)
def preview_recommendations(
    request: RecommendationRequest,
    settings: Settings = Depends(get_settings),
    catalog: CatalogRepository = Depends(get_preview_catalog_repository),
) -> RecommendationResponse:
    """Stateless content preview; disabled in production when configured."""
    if not settings.enable_preview:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Not found",
        )
    return recommend(
        catalog.list_artworks(),
        request.preferences,
        excluded_types=request.excluded_types,
        limit=request.limit,
    )

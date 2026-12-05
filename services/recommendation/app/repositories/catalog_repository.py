"""Read-only catalog access for the content recommendation service."""

from __future__ import annotations

import json
import threading
import time
from pathlib import Path
from typing import Any, Callable, Protocol

from pydantic import ValidationError

from app.domain.recommendation import Artwork

DEFAULT_CATALOG_PATH = (
    Path(__file__).resolve().parents[4] / "data" / "curated" / "artworks.json"
)
DEFAULT_CATALOG_CACHE_TTL_SECONDS = 30.0


class CatalogDataError(RuntimeError):
    """Raised when a catalog document exists but cannot be validated."""

    def __init__(self, document_id: str, cause: Exception) -> None:
        super().__init__(
            f"Catalog document {document_id} failed schema validation"
        )
        self.document_id = document_id
        self.cause = cause


class CatalogRepository(Protocol):
    def list_artworks(self) -> list[Artwork]:
        """Return the current catalog in a stable source order."""


class CachedCatalogRepository:
    """Short-lived process cache around a read-only catalog repository.

    The catalog is static between seed/import operations. A short TTL avoids
    a full Firestore collection read on every recommendation request while
    still allowing a bounded refresh after a catalog change. The cache is
    per-process; a restart naturally clears it.
    """

    def __init__(
        self,
        delegate: CatalogRepository,
        *,
        ttl_seconds: float = DEFAULT_CATALOG_CACHE_TTL_SECONDS,
        clock: Callable[[], float] = time.monotonic,
    ) -> None:
        if ttl_seconds <= 0:
            raise ValueError("catalog cache TTL must be positive")
        self._delegate = delegate
        self._ttl_seconds = ttl_seconds
        self._clock = clock
        self._lock = threading.Lock()
        self._cached: tuple[Artwork, ...] | None = None
        self._expires_at = 0.0

    def list_artworks(self) -> list[Artwork]:
        now = self._clock()
        with self._lock:
            if self._cached is not None and now < self._expires_at:
                return list(self._cached)

        artworks = self._delegate.list_artworks()
        with self._lock:
            self._cached = tuple(artworks)
            self._expires_at = self._clock() + self._ttl_seconds
        return list(artworks)

    def invalidate(self) -> None:
        with self._lock:
            self._cached = None
            self._expires_at = 0.0


class JsonArtworkCatalog:
    """Load the canonical JSON catalog without Firestore or credentials."""

    def __init__(self, path: Path | None = None) -> None:
        self._path = path or DEFAULT_CATALOG_PATH

    def list_artworks(self) -> list[Artwork]:
        payload = json.loads(self._path.read_text(encoding="utf-8"))
        if not isinstance(payload, list):
            raise ValueError(f"{self._path} must contain a JSON array")
        return [Artwork.model_validate(record) for record in payload]


class FirestoreArtworkCatalog:
    """Read the canonical artwork collection with the Admin SDK."""

    def __init__(self, client: Any | None = None) -> None:
        if client is None:
            from app.core.firebase import get_firestore_client

            client = get_firestore_client()
        self._client = client

    def list_artworks(self) -> list[Artwork]:
        artworks: list[Artwork] = []
        for document in self._client.collection("artworks").get():
            try:
                artworks.append(
                    Artwork.model_validate(document.to_dict() or {})
                )
            except ValidationError as exc:
                raise CatalogDataError(document.id, exc) from exc
        return artworks

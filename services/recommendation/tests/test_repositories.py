from __future__ import annotations

import pytest

from app.domain.profile import UserProfile
from app.repositories.catalog_repository import (
    CachedCatalogRepository,
    CatalogDataError,
    FirestoreArtworkCatalog,
)
from app.repositories.interaction_repository import FirestoreInteractionRepository
from app.repositories.profile_repository import FirestoreProfileRepository


class FakeSnapshot:
    def __init__(self, document_id: str, data: dict | None) -> None:
        self.id = document_id
        self.exists = data is not None
        self._data = data or {}

    def to_dict(self) -> dict:
        return self._data


class FakeDocument:
    def __init__(self, client: "FakeClient", path: tuple[str, ...]) -> None:
        self.client = client
        self.path = path

    def get(self) -> FakeSnapshot:
        return FakeSnapshot(self.path[-1], self.client.data.get(self.path))

    def collection(self, name: str):
        return FakeCollection(self.client, (*self.path, name))


class FakeCollection:
    def __init__(self, client: "FakeClient", path: tuple[str, ...]) -> None:
        self.client = client
        self.path = path

    def document(self, document_id: str) -> FakeDocument:
        return FakeDocument(self.client, (*self.path, document_id))

    def where(self, field: str, operator: str, value: object) -> "FakeQuery":
        if operator != "==":
            raise AssertionError(f"unsupported fake query operator: {operator}")
        return FakeQuery(self, field, value)

    def get(self) -> list[FakeSnapshot]:
        prefix = self.path
        return [
            FakeSnapshot(name[-1], value)
            for name, value in self.client.data.items()
            if name[:-1] == prefix and value is not None
        ]


class FakeQuery:
    def __init__(self, collection: FakeCollection, field: str, value: object) -> None:
        self.collection = collection
        self.field = field
        self.value = value

    def get(self) -> list[FakeSnapshot]:
        prefix = self.collection.path
        return [
            FakeSnapshot(name[-1], data)
            for name, data in self.collection.client.data.items()
            if name[:-1] == prefix
            and data is not None
            and data.get(self.field) == self.value
        ]


class FakeClient:
    def __init__(self, data: dict[tuple[str, ...], dict]) -> None:
        self.data = data

    def collection(self, name: str) -> FakeCollection:
        return FakeCollection(self, (name,))


def profile_data(*, movements: list[str] | None = None) -> dict:
    return {
        "preferences": {
            "movements": movements or ["baroque"],
            "artworkTypes": ["painting"],
            "colors": ["warm"],
            "themes": ["portrait"],
            "periods": ["baroque"],
            "version": 1,
        },
        "excludedTypes": ["sculpture"],
    }


def artwork_data(artwork_id: str) -> dict:
    return {
        "artworkId": artwork_id,
        "title": f"Title {artwork_id}",
        "artist": "Artist",
        "artistId": "artist_a",
        "artworkType": "painting",
        "artMovement": "baroque",
        "colors": ["warm"],
        "themes": ["portrait"],
        "historicalPeriod": "baroque",
    }


def test_profile_repository_loads_and_validates_profile() -> None:
    repository = FirestoreProfileRepository(
        FakeClient({("users", "alice"): profile_data()})
    )

    profile = repository.get_profile("alice")

    assert isinstance(profile, UserProfile)
    assert profile.preferences.movements == ["baroque"]
    assert profile.excluded_types == ["sculpture"]


def test_profile_repository_handles_missing_and_malformed_profiles() -> None:
    repository = FirestoreProfileRepository(
        FakeClient(
            {
                ("users", "bad"): {
                    "preferences": {"movements": ["not_a_movement"]},
                }
            }
        )
    )

    assert repository.get_profile("missing") is None
    assert repository.get_profile("bad") is None


def test_interaction_repository_returns_only_disliked_ids() -> None:
    client = FakeClient(
        {
            ("users", "alice", "interactions", "met_1"): {
                "artworkId": "met_1",
                "reaction": "dislike",
                "saved": True,
            },
            ("users", "alice", "interactions", "met_2"): {
                "artworkId": "met_2",
                "reaction": "like",
                "saved": False,
            },
            ("users", "alice", "interactions", "met_3"): {
                "artworkId": "met_3",
                "reaction": None,
                "saved": True,
            },
        }
    )

    disliked = FirestoreInteractionRepository(client).list_disliked_artwork_ids(
        "alice"
    )

    assert disliked == {"met_1"}


def test_interaction_repository_returns_empty_for_empty_collection() -> None:
    client = FakeClient({})

    disliked = FirestoreInteractionRepository(client).list_disliked_artwork_ids(
        "alice"
    )

    assert disliked == set()


def test_interaction_repository_returns_liked_ids_separately() -> None:
    client = FakeClient(
        {
            ("users", "alice", "interactions", "met_like"): {
                "artworkId": "met_like",
                "reaction": "like",
                "saved": False,
            },
            ("users", "alice", "interactions", "met_dislike"): {
                "artworkId": "met_dislike",
                "reaction": "dislike",
                "saved": False,
            },
        }
    )
    repository = FirestoreInteractionRepository(client)

    assert repository.list_liked_artwork_ids("alice") == {"met_like"}
    assert repository.list_disliked_artwork_ids("alice") == {"met_dislike"}


def test_fake_collection_does_not_support_legacy_doc_alias() -> None:
    assert hasattr(FakeCollection, "document")
    assert not hasattr(FakeCollection, "doc")


class CountingCatalog:
    def __init__(self) -> None:
        self.calls = 0

    def list_artworks(self) -> list[object]:
        self.calls += 1
        return [object()]


def test_catalog_cache_reuses_reads_until_ttl_then_invalidates() -> None:
    now = [0.0]
    delegate = CountingCatalog()
    cache = CachedCatalogRepository(
        delegate,
        ttl_seconds=10,
        clock=lambda: now[0],
    )

    cache.list_artworks()
    cache.list_artworks()
    assert delegate.calls == 1

    now[0] = 10.1
    cache.list_artworks()
    assert delegate.calls == 2

    cache.invalidate()
    cache.list_artworks()
    assert delegate.calls == 3


def test_firestore_catalog_repository_validates_artwork_documents() -> None:
    client = FakeClient(
        {
            ("artworks", "met_1"): artwork_data("met_1"),
            ("artworks", "met_2"): artwork_data("met_2"),
        }
    )

    artworks = FirestoreArtworkCatalog(client).list_artworks()

    assert {artwork.artwork_id for artwork in artworks} == {"met_1", "met_2"}


def test_firestore_catalog_rejects_malformed_documents_with_document_id() -> None:
    client = FakeClient(
        {
            ("artworks", "met_bad"): {
                "artworkId": "met_bad",
                "title": "Malformed",
            }
        }
    )

    with pytest.raises(CatalogDataError) as error:
        FirestoreArtworkCatalog(client).list_artworks()

    assert error.value.document_id == "met_bad"

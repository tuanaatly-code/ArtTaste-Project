from __future__ import annotations

import pytest
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials
from fastapi.testclient import TestClient
from firebase_admin import auth as firebase_auth
from google.api_core.exceptions import PermissionDenied, ServiceUnavailable
from google.auth.exceptions import DefaultCredentialsError
from pydantic import ValidationError

from app.api.recommendations import (
    get_authenticated_uid,
    get_firestore_catalog_repository,
    get_interaction_repository,
    get_preview_catalog_repository,
    get_profile_repository,
)
from app.core import firebase as firebase_module
from app.core.config import Settings, get_settings
from app.core.firebase import (
    FirebaseConfigurationError,
    get_authenticated_uid as real_get_authenticated_uid,
)
from app.domain.profile import UserProfile
from app.domain.recommendation import Artwork, Preferences
from app.main import app
from app.repositories.catalog_repository import CatalogDataError, JsonArtworkCatalog


class FakeCatalog:
    def __init__(self, artworks: list[Artwork]) -> None:
        self._artworks = artworks

    def list_artworks(self) -> list[Artwork]:
        return self._artworks


class FakeProfileRepository:
    def __init__(self, profiles: dict[str, UserProfile]) -> None:
        self._profiles = profiles

    def get_profile(self, uid: str) -> UserProfile | None:
        return self._profiles.get(uid)


class FakeInteractionRepository:
    def __init__(
        self,
        disliked: set[str],
        liked: set[str] | None = None,
    ) -> None:
        self._disliked = disliked
        self._liked = liked or set()

    def list_disliked_artwork_ids(self, uid: str) -> set[str]:
        return self._disliked

    def list_liked_artwork_ids(self, uid: str) -> set[str]:
        return self._liked


class FailingProfileRepository:
    def get_profile(self, uid: str) -> UserProfile | None:
        raise ServiceUnavailable("profile backend down")


class FailingCatalog:
    def list_artworks(self) -> list[Artwork]:
        raise PermissionDenied("catalog permission denied")


class MalformedCatalog:
    def list_artworks(self) -> list[Artwork]:
        raise CatalogDataError("met_bad", ValueError("sensitive schema detail"))


def artwork(
    artwork_id: str,
    *,
    artist_id: str = "artist_a",
    artwork_type: str = "painting",
    movement: str | None = "baroque",
    colors: tuple[str, ...] = ("warm",),
    themes: tuple[str, ...] = ("portrait",),
    period: str | None = "baroque",
) -> Artwork:
    return Artwork(
        artwork_id=artwork_id,
        title=f"Title {artwork_id}",
        artist=f"Artist {artist_id}",
        artist_id=artist_id,
        artwork_type=artwork_type,
        art_movement=movement,
        colors=list(colors),
        themes=list(themes),
        historical_period=period,
    )


def _client_with_catalog(artworks: list[Artwork]) -> TestClient:
    app.dependency_overrides[get_preview_catalog_repository] = lambda: FakeCatalog(
        artworks
    )
    app.dependency_overrides[get_settings] = lambda: Settings(enable_preview=True)
    return TestClient(app)


def _clear_overrides() -> None:
    app.dependency_overrides.clear()


def test_health_still_works() -> None:
    response = TestClient(app).get("/health")

    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_preview_endpoint_returns_explained_recommendations() -> None:
    client = _client_with_catalog([artwork("met_1")])
    try:
        response = client.post(
            "/v1/recommendations/preview",
            json={
                "preferences": {
                    "movements": ["baroque"],
                    "artworkTypes": ["painting"],
                    "colors": ["warm"],
                    "themes": ["portrait"],
                    "periods": ["baroque"],
                },
                "excludedTypes": [],
                "limit": 10,
            },
        )
    finally:
        _clear_overrides()

    assert response.status_code == 200
    body = response.json()
    assert body["candidateCount"] == 1
    assert body["excludedCount"] == 0
    assert body["fallbackUsed"] is False
    assert body["items"][0]["artworkId"] == "met_1"
    assert body["items"][0]["score"] == 1.0
    assert "movement: baroque" in body["items"][0]["explanation"]
    assert "matchedCategories" in body["items"][0]


def test_preview_endpoint_applies_exclusions() -> None:
    client = _client_with_catalog(
        [
            artwork("met_paint", artwork_type="painting"),
            artwork(
                "met_photo",
                artist_id="artist_b",
                artwork_type="photography",
            ),
        ]
    )
    try:
        response = client.post(
            "/v1/recommendations/preview",
            json={
                "preferences": {
                    "artworkTypes": ["painting", "photography"],
                },
                "excludedTypes": ["painting"],
            },
        )
    finally:
        _clear_overrides()

    assert response.status_code == 200
    body = response.json()
    assert [item["artworkId"] for item in body["items"]] == ["met_photo"]
    assert body["excludedCount"] == 1


def test_preview_endpoint_validates_unknown_preference_values() -> None:
    client = _client_with_catalog([artwork("met_1")])
    try:
        response = client.post(
            "/v1/recommendations/preview",
            json={
                "preferences": {
                    "movements": ["not_a_movement"],
                }
            },
        )
    finally:
        _clear_overrides()

    assert response.status_code == 422


def test_preview_endpoint_validates_limit() -> None:
    client = _client_with_catalog([artwork("met_1")])
    try:
        response = client.post(
            "/v1/recommendations/preview",
            json={"limit": 0},
        )
    finally:
        _clear_overrides()

    assert response.status_code == 422


def test_preview_endpoint_handles_empty_preferences() -> None:
    client = _client_with_catalog(
        [
            artwork("met_1", artist_id="artist_a"),
            artwork("met_2", artist_id="artist_b"),
        ]
    )
    try:
        response = client.post(
            "/v1/recommendations/preview",
            json={"preferences": {}, "limit": 2},
        )
    finally:
        _clear_overrides()

    assert response.status_code == 200
    body = response.json()
    assert body["fallbackUsed"] is True
    assert len(body["items"]) == 2
    assert all(item["score"] == 0.0 for item in body["items"])


def test_canonical_catalog_loads_with_actual_schema() -> None:
    artworks = JsonArtworkCatalog().list_artworks()

    assert len(artworks) == 120
    assert len({artwork.artwork_id for artwork in artworks}) == 120


def _authenticated_client(
    *,
    profile: UserProfile | None = None,
    disliked: set[str] | None = None,
    catalog: list[Artwork] | None = None,
) -> TestClient:
    app.dependency_overrides[get_authenticated_uid] = lambda: "alice"
    app.dependency_overrides[get_profile_repository] = lambda: (
        FakeProfileRepository({"alice": profile} if profile is not None else {})
    )
    app.dependency_overrides[get_interaction_repository] = lambda: (
        FakeInteractionRepository(disliked or set())
    )
    app.dependency_overrides[get_firestore_catalog_repository] = lambda: FakeCatalog(
        catalog or []
    )
    return TestClient(app)


def test_authenticated_endpoint_uses_verified_uid_and_profile() -> None:
    profile = UserProfile(
        preferences=Preferences(
            movements=["baroque"],
            artwork_types=["painting"],
            colors=["warm"],
            themes=["portrait"],
            periods=["baroque"],
        )
    )
    client = _authenticated_client(
        profile=profile,
        catalog=[artwork("met_1")],
    )
    try:
        response = client.get("/v1/recommendations")
    finally:
        _clear_overrides()

    assert response.status_code == 200
    body = response.json()
    assert body["items"][0]["artworkId"] == "met_1"
    assert body["items"][0]["score"] == 1.0


def test_authenticated_endpoint_requires_token() -> None:
    response = TestClient(app).get("/v1/recommendations")

    assert response.status_code == 401


def test_authenticated_endpoint_rejects_invalid_token(monkeypatch) -> None:
    def invalid_token(_token: str) -> dict:
        raise firebase_auth.InvalidIdTokenError("invalid token")

    monkeypatch.setattr(
        "app.core.firebase.verify_firebase_token",
        invalid_token,
    )

    response = TestClient(app).get(
        "/v1/recommendations",
        headers={"Authorization": "Bearer not-a-real-token"},
    )

    assert response.status_code == 401


def test_unexpected_verification_exception_is_not_mapped_to_401(
    monkeypatch,
) -> None:
    def unexpected(_token: str) -> dict:
        raise RuntimeError("programming failure")

    monkeypatch.setattr(
        firebase_module,
        "verify_firebase_token",
        unexpected,
    )

    with pytest.raises(RuntimeError):
        real_get_authenticated_uid(
            HTTPAuthorizationCredentials(
                scheme="Bearer",
                credentials="token",
            )
        )


def test_verify_token_enables_revocation_checking(monkeypatch) -> None:
    app_marker = object()
    calls: dict[str, object] = {}

    def fake_verify(token, app=None, check_revoked=False):
        calls.update(token=token, app=app, check_revoked=check_revoked)
        return {"uid": "alice"}

    monkeypatch.setattr(firebase_module, "get_firebase_app", lambda: app_marker)
    monkeypatch.setattr(firebase_module.auth, "verify_id_token", fake_verify)

    payload = firebase_module.verify_firebase_token("signed-token")

    assert payload == {"uid": "alice"}
    assert calls == {
        "token": "signed-token",
        "app": app_marker,
        "check_revoked": True,
    }


def test_revoked_token_maps_to_401(monkeypatch) -> None:
    def revoked_token(_token: str) -> dict:
        raise firebase_auth.RevokedIdTokenError("revoked")

    monkeypatch.setattr(firebase_module, "verify_firebase_token", revoked_token)

    with pytest.raises(HTTPException) as error:
        real_get_authenticated_uid(
            HTTPAuthorizationCredentials(
                scheme="Bearer",
                credentials="revoked-token",
            )
        )

    assert error.value.status_code == 401
    assert "revoked" not in error.value.detail.lower()


def test_configuration_failure_maps_to_503(monkeypatch) -> None:
    def unavailable(_token: str) -> dict:
        raise FirebaseConfigurationError("missing credentials")

    monkeypatch.setattr(firebase_module, "verify_firebase_token", unavailable)

    with pytest.raises(HTTPException) as error:
        real_get_authenticated_uid(
            HTTPAuthorizationCredentials(
                scheme="Bearer",
                credentials="token",
            )
        )

    assert error.value.status_code == 503
    assert "credentials" not in error.value.detail.lower()


def test_default_credentials_failure_maps_to_503(monkeypatch) -> None:
    def unavailable(_token: str) -> dict:
        raise DefaultCredentialsError("missing ADC")

    monkeypatch.setattr(firebase_module, "verify_firebase_token", unavailable)

    with pytest.raises(HTTPException) as error:
        real_get_authenticated_uid(
            HTTPAuthorizationCredentials(
                scheme="Bearer",
                credentials="token",
            )
        )

    assert error.value.status_code == 503
    assert "adc" not in error.value.detail.lower()


def test_auth_network_failure_maps_to_503(monkeypatch) -> None:
    def unavailable(_token: str) -> dict:
        raise firebase_auth.CertificateFetchError(
            "certificate endpoint unavailable",
            OSError("network down"),
        )

    monkeypatch.setattr(firebase_module, "verify_firebase_token", unavailable)

    with pytest.raises(HTTPException) as error:
        real_get_authenticated_uid(
            HTTPAuthorizationCredentials(
                scheme="Bearer",
                credentials="token",
            )
        )

    assert error.value.status_code == 503
    assert "network" not in error.value.detail.lower()


def test_preview_is_disabled_by_default() -> None:
    assert Settings().enable_preview is False


def test_production_rejects_enabled_preview() -> None:
    with pytest.raises(ValidationError):
        Settings(environment="production", enable_preview=True)


def test_dependency_failure_returns_controlled_503() -> None:
    app.dependency_overrides[get_authenticated_uid] = lambda: "alice"
    app.dependency_overrides[get_profile_repository] = lambda: FailingProfileRepository()
    app.dependency_overrides[get_firestore_catalog_repository] = lambda: FakeCatalog([])
    app.dependency_overrides[get_interaction_repository] = lambda: FakeInteractionRepository(
        set()
    )
    try:
        response = TestClient(app).get("/v1/recommendations")
    finally:
        _clear_overrides()

    assert response.status_code == 503
    assert response.json()["detail"] == (
        "Recommendation dependencies are temporarily unavailable"
    )
    assert "down" not in response.text


def test_catalog_dependency_failure_returns_controlled_503() -> None:
    app.dependency_overrides[get_authenticated_uid] = lambda: "alice"
    app.dependency_overrides[get_profile_repository] = lambda: FakeProfileRepository(
        {}
    )
    app.dependency_overrides[get_firestore_catalog_repository] = lambda: FailingCatalog()
    app.dependency_overrides[get_interaction_repository] = lambda: FakeInteractionRepository(
        set()
    )
    try:
        response = TestClient(app).get("/v1/recommendations")
    finally:
        _clear_overrides()

    assert response.status_code == 503


def test_malformed_catalog_returns_controlled_503_without_details() -> None:
    app.dependency_overrides[get_authenticated_uid] = lambda: "alice"
    app.dependency_overrides[get_profile_repository] = lambda: FakeProfileRepository(
        {}
    )
    app.dependency_overrides[get_firestore_catalog_repository] = lambda: (
        MalformedCatalog()
    )
    app.dependency_overrides[get_interaction_repository] = lambda: FakeInteractionRepository(
        set()
    )
    try:
        response = TestClient(app).get("/v1/recommendations")
    finally:
        _clear_overrides()

    assert response.status_code == 503
    assert "sensitive schema detail" not in response.text
    assert "met_bad" not in response.text


def test_missing_token_is_not_converted_to_dependency_503() -> None:
    response = TestClient(app).get("/v1/recommendations")

    assert response.status_code == 401


def test_uid_comes_from_verified_token_not_request_data(monkeypatch) -> None:
    monkeypatch.setattr(
        "app.core.firebase.verify_firebase_token",
        lambda token: {"uid": "verified-alice"},
    )

    from fastapi.security import HTTPAuthorizationCredentials

    uid = real_get_authenticated_uid(
        HTTPAuthorizationCredentials(
            scheme="Bearer",
            credentials="valid-token",
        )
    )
    assert uid == "verified-alice"


def test_authenticated_endpoint_filters_dislikes() -> None:
    profile = UserProfile(
        preferences=Preferences(artwork_types=["painting"]),
    )
    client = _authenticated_client(
        profile=profile,
        disliked={"met_1"},
        catalog=[artwork("met_1"), artwork("met_2")],
    )
    try:
        response = client.get("/v1/recommendations")
    finally:
        _clear_overrides()

    assert response.status_code == 200
    assert [item["artworkId"] for item in response.json()["items"]] == ["met_2"]


def test_authenticated_endpoint_handles_missing_profile_as_cold_start() -> None:
    client = _authenticated_client(
        profile=None,
        catalog=[artwork("met_1", artist_id="artist_a")],
    )
    try:
        response = client.get("/v1/recommendations")
    finally:
        _clear_overrides()

    assert response.status_code == 200
    body = response.json()
    assert body["fallbackUsed"] is True
    assert body["items"][0]["artworkId"] == "met_1"
    assert body["items"][0]["score"] == 0.0


def test_preview_can_be_disabled_by_configuration() -> None:
    app.dependency_overrides[get_settings] = lambda: Settings(enable_preview=False)
    try:
        response = TestClient(app).post(
            "/v1/recommendations/preview",
            json={"preferences": {}, "limit": 1},
        )
    finally:
        _clear_overrides()

    assert response.status_code == 404


def test_missing_firebase_configuration_fails_closed(monkeypatch) -> None:
    from app.core import firebase

    firebase.get_firebase_app.cache_clear()
    monkeypatch.setattr(
        firebase,
        "get_settings",
        lambda: Settings(firebase_project_id=None),
    )
    try:
        with pytest.raises(firebase.FirebaseConfigurationError):
            firebase.get_firebase_app()
    finally:
        firebase.get_firebase_app.cache_clear()

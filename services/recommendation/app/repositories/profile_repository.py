"""Firestore-backed profile repository for the recommendation service."""

from __future__ import annotations

from typing import Any, Protocol

from pydantic import ValidationError

from app.domain.profile import UserProfile


class ProfileRepository(Protocol):
    def get_profile(self, uid: str) -> UserProfile | None:
        """Return a validated profile, or None when no usable profile exists."""


class FirestoreProfileRepository:
    def __init__(self, client: Any | None = None) -> None:
        if client is None:
            from app.core.firebase import get_firestore_client

            client = get_firestore_client()
        self._client = client

    def get_profile(self, uid: str) -> UserProfile | None:
        document = self._client.collection("users").document(uid).get()
        if not document.exists:
            return None
        data = document.to_dict() or {}
        try:
            return UserProfile.model_validate(data)
        except ValidationError:
            # A malformed profile must not crash recommendations; the endpoint
            # treats it like a missing profile and uses cold-start preferences.
            return None

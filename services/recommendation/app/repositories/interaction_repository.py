"""Read-only Firestore interaction access for recommendation filtering."""

from __future__ import annotations

from typing import Any, Protocol


class InteractionRepository(Protocol):
    def list_disliked_artwork_ids(self, uid: str) -> set[str]:
        """Return artwork IDs with an explicit dislike for this user."""

    def list_liked_artwork_ids(self, uid: str) -> set[str]:
        """Return artwork IDs with an explicit like for this user."""


class FirestoreInteractionRepository:
    def __init__(self, client: Any | None = None) -> None:
        if client is None:
            from app.core.firebase import get_firestore_client

            client = get_firestore_client()
        self._client = client

    def list_disliked_artwork_ids(self, uid: str) -> set[str]:
        return self._reaction_artwork_ids(uid, "dislike")

    def list_liked_artwork_ids(self, uid: str) -> set[str]:
        return self._reaction_artwork_ids(uid, "like")

    def _reaction_artwork_ids(self, uid: str, reaction: str) -> set[str]:
        documents = (
            self._client.collection("users")
            .document(uid)
            .collection("interactions")
            .where("reaction", "==", reaction)
            .get()
        )
        artwork_ids: set[str] = set()
        for document in documents:
            data = document.to_dict() or {}
            artwork_id = data.get("artworkId", document.id)
            if isinstance(artwork_id, str) and artwork_id:
                artwork_ids.add(artwork_id)
        return artwork_ids

"""Production-only, create-only migration for ArtTaste's catalog.

This script is intentionally separate from the Emulator importers. The
existing Emulator scripts remain unchanged and retain their own safeguards.

The target is fixed to the ArtTaste production project and the default
Firestore database. Only ``artists`` and ``artworks`` are in scope.

Default mode is a local dry run. Production writes require an explicit
``--apply`` and an existing authorized Application Default Credential.
"""

from __future__ import annotations

import argparse
import os
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Sequence

from seed_firestore import (
    EXPECTED_ARTISTS,
    EXPECTED_ARTWORKS,
    load_records,
    validate_dataset,
)

PROJECT_ID = "arttaste-5f8bc"
DATABASE_ID = "(default)"
ALLOWED_COLLECTIONS = ("artists", "artworks")
MAX_BATCH_SIZE = 400

REPO_ROOT = Path(__file__).resolve().parents[2]
ARTISTS_PATH = REPO_ROOT / "data" / "curated" / "artists.json"
ARTWORKS_PATH = REPO_ROOT / "data" / "curated" / "artworks.json"

EMULATOR_ENVIRONMENT_VARIABLES = (
    "FIRESTORE_EMULATOR_HOST",
    "FIREBASE_AUTH_EMULATOR_HOST",
    "FIREBASE_EMULATOR_HOST",
)
_SERVER_TIMESTAMP_PLACEHOLDER = object()


class MigrationError(RuntimeError):
    """Base class for safe migration failures."""


class MigrationConfigurationError(MigrationError):
    """The environment or target configuration is not safe for production."""


class MigrationValidationError(MigrationError):
    """Source records do not satisfy the canonical or reference checks."""


class MigrationConflictError(MigrationError):
    """One or more target documents already exist."""

    def __init__(self, conflicts: Sequence[str]) -> None:
        self.conflicts = tuple(conflicts)
        preview = ", ".join(self.conflicts[:20])
        if len(self.conflicts) > 20:
            preview += f", ... ({len(self.conflicts)} total)"
        super().__init__(f"target documents already exist: {preview}")


class MigrationExecutionError(MigrationError):
    """A write operation failed."""

    def __init__(self, message: str, *, completed_documents: int) -> None:
        self.completed_documents = completed_documents
        super().__init__(
            f"{message}; completed documents before failure: "
            f"{completed_documents}"
        )


@dataclass(frozen=True)
class PlannedDocument:
    collection: str
    document_id: str
    data: dict[str, Any]


@dataclass(frozen=True)
class MigrationPlan:
    documents: tuple[PlannedDocument, ...]

    @property
    def artist_count(self) -> int:
        return sum(1 for item in self.documents if item.collection == "artists")

    @property
    def artwork_count(self) -> int:
        return sum(1 for item in self.documents if item.collection == "artworks")

    @property
    def total_count(self) -> int:
        return len(self.documents)

    @property
    def batch_count(self) -> int:
        return sum(
            1
            for collection in ALLOWED_COLLECTIONS
            if any(item.collection == collection for item in self.documents)
        )


def _assert_safe_environment() -> None:
    """Reject any Emulator or mismatched project environment before I/O."""
    for variable in EMULATOR_ENVIRONMENT_VARIABLES:
        if os.environ.get(variable):
            raise MigrationConfigurationError(
                f"{variable} is set; production migration is forbidden"
            )

    configured_project = os.environ.get("ARTTASTE_FIREBASE_PROJECT_ID")
    if configured_project and configured_project.strip() != PROJECT_ID:
        raise MigrationConfigurationError(
            "ARTTASTE_FIREBASE_PROJECT_ID does not match the fixed production "
            f"project {PROJECT_ID}"
        )


def _assert_collection(collection: str) -> None:
    if collection not in ALLOWED_COLLECTIONS:
        raise MigrationConfigurationError(
            f"collection {collection!r} is outside the migration allowlist"
        )


def _check_document_id(kind: str, record: dict[str, Any]) -> str:
    id_field = "artistId" if kind == "artists" else "artworkId"
    document_id = record.get(id_field)
    if not isinstance(document_id, str) or not document_id.strip():
        raise MigrationValidationError(f"{kind} record has no {id_field}")
    if document_id != document_id.strip():
        raise MigrationValidationError(
            f"{id_field} contains surrounding whitespace: {document_id!r}"
        )
    return document_id


def validate_source(
    artists: list[dict[str, Any]],
    artworks: list[dict[str, Any]],
) -> None:
    """Run the established canonical validation and count checks."""
    errors = validate_dataset(artworks, artists)
    if errors:
        raise MigrationValidationError(
            "source validation failed:\n" + "\n".join(f"- {error}" for error in errors)
        )
    if len(artists) != EXPECTED_ARTISTS:
        raise MigrationValidationError(
            f"expected {EXPECTED_ARTISTS} artists, found {len(artists)}"
        )
    if len(artworks) != EXPECTED_ARTWORKS:
        raise MigrationValidationError(
            f"expected {EXPECTED_ARTWORKS} artworks, found {len(artworks)}"
        )


def build_document(
    record: dict[str, Any],
    *,
    timestamp: Any,
) -> dict[str, Any]:
    """Preserve factual fields and add only migration-owned fields."""
    data = dict(record)
    data["schemaVersion"] = 1
    data["createdAt"] = timestamp
    data["updatedAt"] = timestamp
    return data


def build_plan(
    artists: list[dict[str, Any]],
    artworks: list[dict[str, Any]],
    *,
    timestamp: Any,
) -> MigrationPlan:
    validate_source(artists, artworks)
    documents: list[PlannedDocument] = []

    for artist in artists:
        _assert_collection("artists")
        document_id = _check_document_id("artists", artist)
        documents.append(
            PlannedDocument(
                collection="artists",
                document_id=document_id,
                data=build_document(artist, timestamp=timestamp),
            )
        )

    artist_ids = {artist["artistId"] for artist in artists}
    for artwork in artworks:
        _assert_collection("artworks")
        document_id = _check_document_id("artworks", artwork)
        if artwork["artistId"] not in artist_ids:
            raise MigrationValidationError(
                f"{document_id}: artist reference does not resolve"
            )
        documents.append(
            PlannedDocument(
                collection="artworks",
                document_id=document_id,
                data=build_document(artwork, timestamp=timestamp),
            )
        )

    return MigrationPlan(tuple(documents))


def _server_timestamp() -> Any:
    """Load Firestore's sentinel only when a write is actually requested."""
    from firebase_admin import firestore

    return firestore.SERVER_TIMESTAMP


def initialize_production_db() -> Any:
    """Initialize the fixed production database using ADC only."""
    import firebase_admin
    from firebase_admin import firestore

    if firebase_admin._apps:
        raise MigrationConfigurationError(
            "a Firebase Admin app is already initialized; refusing to reuse it"
        )

    app = firebase_admin.initialize_app(options={"projectId": PROJECT_ID})
    if getattr(app, "project_id", None) != PROJECT_ID:
        raise MigrationConfigurationError(
            "Firebase Admin did not initialize with the fixed production project"
        )

    return firestore.client(app=app, database_id=DATABASE_ID)


def find_conflicts(db: Any, plan: MigrationPlan) -> list[str]:
    """Return existing target IDs without modifying them."""
    conflicts: list[str] = []
    for item in plan.documents:
        _assert_collection(item.collection)
        document = db.collection(item.collection).document(item.document_id).get()
        if getattr(document, "exists", False):
            conflicts.append(f"{item.collection}/{item.document_id}")
    return conflicts


def apply_create_only(
    db: Any,
    plan: MigrationPlan,
    *,
    batch_size: int = MAX_BATCH_SIZE,
) -> int:
    """Write only new documents using Firestore batch create semantics."""
    if batch_size < 1 or batch_size > MAX_BATCH_SIZE:
        raise MigrationConfigurationError(
            f"batch size must be between 1 and {MAX_BATCH_SIZE}"
        )

    conflicts = find_conflicts(db, plan)
    if conflicts:
        raise MigrationConflictError(conflicts)

    completed = 0
    for collection in ALLOWED_COLLECTIONS:
        _assert_collection(collection)
        items = [item for item in plan.documents if item.collection == collection]
        for start in range(0, len(items), batch_size):
            chunk = items[start : start + batch_size]
            batch = db.batch()
            for item in chunk:
                _assert_collection(item.collection)
                reference = db.collection(item.collection).document(
                    item.document_id
                )
                # create() is intentionally used instead of set(): a race
                # cannot overwrite an existing document.
                batch.create(reference, item.data)
            try:
                batch.commit()
            except Exception as exc:
                raise MigrationExecutionError(
                    f"Firestore batch commit failed for {collection}",
                    completed_documents=completed,
                ) from exc
            completed += len(chunk)
    return completed


def print_plan(plan: MigrationPlan, *, applied: bool) -> None:
    mode = "APPLY" if applied else "DRY RUN"
    print(f"Production migration plan ({mode})")
    print(f"  Target project: {PROJECT_ID}")
    print(f"  Target database: {DATABASE_ID}")
    print(f"  Target collections: {', '.join(ALLOWED_COLLECTIONS)}")
    print(f"  Artists: {plan.artist_count}")
    print(f"  Artworks: {plan.artwork_count}")
    print(f"  Total records: {plan.total_count}")
    print(f"  Planned create operations: {plan.total_count}")
    if applied:
        print("  Created documents: pending until final completion")
        print("  Writes: apply mode")
    else:
        print("  Created documents: 0")
        print("  Writes: 0")


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--apply",
        action="store_true",
        help="Perform create-only writes to the fixed production target.",
    )
    args = parser.parse_args(argv)

    try:
        _assert_safe_environment()
        artists = load_records(ARTISTS_PATH)
        artworks = load_records(ARTWORKS_PATH)
        # Dry-run does not initialize Firebase or require credentials.
        plan = build_plan(
            artists,
            artworks,
            timestamp=(
                _server_timestamp()
                if args.apply
                else _SERVER_TIMESTAMP_PLACEHOLDER
            ),
        )
        print_plan(plan, applied=args.apply)

        if not args.apply:
            print("DRY RUN: no Firebase initialization and no writes performed.")
            return 0

        db = initialize_production_db()
        conflicts = find_conflicts(db, plan)
        if conflicts:
            raise MigrationConflictError(conflicts)

        completed = apply_create_only(db, plan)
        print_plan(plan, applied=True)
        print(f"Production migration completed: {completed} documents created.")
        return 0
    except MigrationError as exc:
        print(f"MIGRATION FAILED: {exc}")
        return 1
    except Exception as exc:  # noqa: BLE001 - safe redacted operational error
        # Do not print credentials or request payloads. The exception type is
        # useful; the message is not assumed safe for secrets.
        print(f"MIGRATION FAILED ({type(exc).__name__}): operation aborted")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

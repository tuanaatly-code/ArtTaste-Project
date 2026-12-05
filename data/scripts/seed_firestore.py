"""Safely import the curated catalog into the Firebase Emulator Suite.

Default mode is a read-only dry run. The only write mode is the explicit
``--emulator`` mode, which requires ``FIRESTORE_EMULATOR_HOST`` and uses the
fixed demo project ``demo-arttaste``. Production import is intentionally not
implemented.
"""

from __future__ import annotations

import argparse
import json
import math
import os
from datetime import datetime
from pathlib import Path
from typing import Any, Callable, Iterable, Sequence

from met_schema import SOURCE_ARTIST_ROLES, validate_record

DEFAULT_ARTISTS = Path("data/curated/artists.json")
DEFAULT_ARTWORKS = Path("data/curated/artworks.json")

EXPECTED_ARTISTS = 29
EXPECTED_ARTWORKS = 120
DEMO_PROJECT_ID = "demo-arttaste"
MAX_BATCH_WRITES = 400
SCHEMA_VERSION = 1
ARTIST_TYPES = {"individual", "collective", "unknown"}
REMBRANDT_SOURCE_ID = "162297"
REMBRANDT_ARTWORK_IDS = frozenset(
    {
        "met_334627",
        "met_343138",
        "met_354632",
        "met_354633",
        "met_354634",
        "met_437406",
        "met_437408",
        "met_437409",
        "met_437410",
        "met_437411",
    }
)
ALLOWED_EMULATOR_HOSTS = frozenset({"localhost", "127.0.0.1", "::1"})

ARTIST_REQUIRED_FIELDS = ("artistId", "name", "artistType", "sourceArtistId")
ARTWORK_REQUIRED_FIELDS = (
    "artworkId",
    "title",
    "artist",
    "artistId",
    "imageUrl",
    "artworkType",
    "colors",
    "themes",
    "sourceMuseum",
    "sourceUrl",
    "isSponsored",
    "license",
    "isPublicDomain",
    "sourceObjectId",
    "sourceArtistId",
    "sourceArtistRole",
    "metadataSource",
)
ARTWORK_NULLABLE_FIELDS = (
    "description",
    "creationDate",
    "artMovement",
    "historicalPeriod",
    "creditLine",
)


class DatasetValidationError(ValueError):
    """Raised before any Firebase initialization when preflight fails."""


class EmulatorConfigurationError(RuntimeError):
    """Raised when emulator mode is not explicitly and safely configured."""


class ImportVerificationError(RuntimeError):
    """Raised when post-import verification finds an inconsistency."""


class BatchImportError(RuntimeError):
    """Raised when a Firestore batch fails."""


class ImportExecutionError(RuntimeError):
    """Raised when an expected Firebase initialization/client operation fails."""


def is_valid_timestamp(value: Any) -> bool:
    """Accept only timezone-aware datetime values returned by Firestore.

    Firestore decodes timestamp fields through
    ``DatetimeWithNanoseconds.from_timestamp_pb``, which attaches UTC
    timezone information. Naive datetimes are not accepted because their
    instant is ambiguous and would not match the SDK's representation.
    """
    return (
        isinstance(value, datetime)
        and value.tzinfo is not None
        and value.utcoffset() is not None
    )


def load_records(path: Path) -> list[dict[str, Any]]:
    payload = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(payload, list):
        raise ValueError(f"{path} must contain a JSON array")
    if not all(isinstance(record, dict) for record in payload):
        raise ValueError(f"{path} must contain only JSON objects")
    return payload


def validate_artists(artists: list[dict[str, Any]]) -> list[str]:
    errors: list[str] = []
    if len(artists) != EXPECTED_ARTISTS:
        errors.append(f"expected {EXPECTED_ARTISTS} artists, found {len(artists)}")

    artist_ids: set[str] = set()
    source_ids: set[str] = set()
    for index, artist in enumerate(artists):
        label = f"artist[{index}]"
        if not isinstance(artist, dict):
            errors.append(f"{label}: must be an object")
            continue
        for field in ARTIST_REQUIRED_FIELDS:
            value = artist.get(field)
            if not isinstance(value, str) or not value:
                errors.append(f"{label}: {field} must be a non-empty string")

        artist_id = artist.get("artistId")
        if isinstance(artist_id, str):
            if artist_id in artist_ids:
                errors.append(f"{artist_id}: duplicate artistId")
            artist_ids.add(artist_id)
        if artist.get("artistType") not in ARTIST_TYPES:
            errors.append(f"{label}: artistType must be an approved value")
        source_id = artist.get("sourceArtistId")
        if isinstance(source_id, str):
            if source_id in source_ids:
                errors.append(f"{source_id}: duplicate sourceArtistId")
            source_ids.add(source_id)

    if "artist_rembrandt_rembrandt_van_rijn" in artist_ids:
        errors.append("duplicate Rembrandt artist record must not be imported")
    if "artist_rembrandt" not in artist_ids:
        errors.append("artist_rembrandt is required")
    else:
        rembrandt = next(
            (artist for artist in artists if artist.get("artistId") == "artist_rembrandt"),
            None,
        )
        if rembrandt is None or rembrandt.get("sourceArtistId") != REMBRANDT_SOURCE_ID:
            errors.append(
                f"artist_rembrandt.sourceArtistId must be {REMBRANDT_SOURCE_ID}"
            )

    return errors


def validate_artworks(
    artworks: list[dict[str, Any]],
    artists: list[dict[str, Any]],
) -> list[str]:
    errors: list[str] = []
    if len(artworks) != EXPECTED_ARTWORKS:
        errors.append(f"expected {EXPECTED_ARTWORKS} artworks, found {len(artworks)}")

    artist_by_id = {
        artist.get("artistId"): artist
        for artist in artists
        if isinstance(artist, dict) and isinstance(artist.get("artistId"), str)
    }
    artwork_ids: set[str] = set()
    source_object_ids: set[str] = set()
    rembrandt_artworks: list[dict[str, Any]] = []

    for index, artwork in enumerate(artworks):
        label = f"artwork[{index}]"
        if not isinstance(artwork, dict):
            errors.append(f"{label}: must be an object")
            continue

        for field in ARTWORK_REQUIRED_FIELDS:
            value = artwork.get(field)
            if value is None or value == "":
                errors.append(f"{label}: {field} is required")
            elif field in {"colors", "themes"} and not isinstance(value, list):
                errors.append(f"{label}: {field} must be a list")
            elif field in {
                "artworkId",
                "title",
                "artist",
                "artistId",
                "imageUrl",
                "artworkType",
                "sourceMuseum",
                "sourceUrl",
                "sourceObjectId",
                "sourceArtistId",
                "sourceArtistRole",
                "metadataSource",
            } and not isinstance(value, str):
                errors.append(f"{label}: {field} must be a string")

        errors.extend(
            f"{label}: {message}"
            for message in validate_record(artwork, require_theme=True)
        )

        if artwork.get("license") != "CC0":
            errors.append(f"{label}: license must be CC0")
        if artwork.get("isPublicDomain") is not True:
            errors.append(f"{label}: isPublicDomain must be true")
        if artwork.get("sourceArtistRole") not in SOURCE_ARTIST_ROLES:
            errors.append(f"{label}: sourceArtistRole must be a known Met role")

        artwork_id = artwork.get("artworkId")
        if isinstance(artwork_id, str):
            if artwork_id in artwork_ids:
                errors.append(f"{artwork_id}: duplicate artworkId")
            artwork_ids.add(artwork_id)
        source_object_id = artwork.get("sourceObjectId")
        if isinstance(source_object_id, str):
            if source_object_id in source_object_ids:
                errors.append(f"{source_object_id}: duplicate sourceObjectId")
            source_object_ids.add(source_object_id)

        artist_id = artwork.get("artistId")
        artist = artist_by_id.get(artist_id)
        if artist is None:
            errors.append(f"{artwork_id}: artistId has no artist record")
        else:
            if artwork.get("sourceArtistId") != artist.get("sourceArtistId"):
                errors.append(
                    f"{artwork_id}: sourceArtistId does not match its artist"
                )
            if artist_id == "artist_rembrandt":
                rembrandt_artworks.append(artwork)

    special_roles = {
        "met_13008": "Former Attribution",
        "met_239479": "Maker",
    }
    artwork_by_id = {
        artwork.get("artworkId"): artwork
        for artwork in artworks
        if isinstance(artwork, dict)
    }
    for artwork_id, expected_role in special_roles.items():
        artwork = artwork_by_id.get(artwork_id)
        if artwork is None:
            errors.append(f"{artwork_id}: required special-case artwork is missing")
        elif artwork.get("sourceArtistRole") != expected_role:
            errors.append(
                f"{artwork_id}: sourceArtistRole must be {expected_role}"
            )

    if len(rembrandt_artworks) != 10:
        errors.append(
            f"artist_rembrandt must have 10 artworks, found {len(rembrandt_artworks)}"
        )
    rembrandt_ids = {artwork.get("artworkId") for artwork in rembrandt_artworks}
    missing_rembrandt = REMBRANDT_ARTWORK_IDS - rembrandt_ids
    unexpected_rembrandt = rembrandt_ids - REMBRANDT_ARTWORK_IDS
    if missing_rembrandt:
        errors.append(
            "artist_rembrandt is missing artworks: "
            + ", ".join(sorted(missing_rembrandt))
        )
    if unexpected_rembrandt:
        errors.append(
            "artist_rembrandt has unexpected artworks: "
            + ", ".join(sorted(str(value) for value in unexpected_rembrandt))
        )

    return errors


def validate_dataset(
    artworks: list[dict[str, Any]],
    artists: list[dict[str, Any]],
) -> list[str]:
    errors = validate_artists(artists)
    errors.extend(validate_artworks(artworks, artists))

    artist_ids = {artist.get("artistId") for artist in artists}
    for artist in artists:
        artist_id = artist.get("artistId")
        if sum(1 for artwork in artworks if artwork.get("artistId") == artist_id) == 0:
            errors.append(f"{artist_id}: artist has no artwork")
    for artwork in artworks:
        if artwork.get("artistId") not in artist_ids:
            errors.append(
                f"{artwork.get('artworkId')}: artistId has no artist record"
            )

    return errors


def build_import_document(
    record: dict[str, Any],
    existing: dict[str, Any] | None,
    server_timestamp: Any,
    *,
    document_id: str | None = None,
    log: Callable[[str], None] | None = None,
) -> dict[str, Any]:
    """Add import metadata without changing factual or null values."""
    document = dict(record)
    document["schemaVersion"] = SCHEMA_VERSION

    existing_created_at = (
        existing.get("createdAt")
        if existing is not None and "createdAt" in existing
        else None
    )
    document["createdAt"] = (
        existing_created_at if is_valid_timestamp(existing_created_at) else server_timestamp
    )
    if (
        existing is not None
        and not is_valid_timestamp(existing_created_at)
        and log is not None
    ):
        label = document_id or record.get("artworkId") or "document"
        log(
            f"{label}: missing or invalid createdAt; "
            "repairing with a new server timestamp"
        )

    document["updatedAt"] = server_timestamp
    return document


def chunks(items: Sequence[Any], size: int) -> Iterable[Sequence[Any]]:
    if size <= 0:
        raise ValueError("chunk size must be positive")
    for start in range(0, len(items), size):
        yield items[start : start + size]


def _existing_documents(db: Any, collection_name: str) -> dict[str, dict[str, Any]]:
    return {
        document.id: document.to_dict() or {}
        for document in db.collection(collection_name).get()
    }


def import_collection(
    db: Any,
    collection_name: str,
    records: list[dict[str, Any]],
    id_field: str,
    server_timestamp: Any,
    *,
    log: Callable[[str], None] = print,
) -> int:
    """Upsert a collection by deterministic ID, in <=400-write batches."""
    if not records:
        log(f"{collection_name}: nothing to import")
        return 0

    existing = _existing_documents(db, collection_name)
    writes: list[tuple[Any, dict[str, Any]]] = []
    for record in records:
        document_id = record[id_field]
        reference = db.collection(collection_name).document(document_id)
        writes.append(
            (
                reference,
                build_import_document(
                    record,
                    existing.get(document_id),
                    server_timestamp,
                    document_id=document_id,
                    log=log,
                ),
            )
        )

    batch_number = 0
    for batch_records in chunks(writes, MAX_BATCH_WRITES):
        batch_number += 1
        batch = db.batch()
        for reference, document in batch_records:
            batch.set(reference, document)
        try:
            batch.commit()
        except Exception as exc:
            raise BatchImportError(
                f"{collection_name}: batch {batch_number} failed: {exc}"
            ) from exc
        log(
            f"{collection_name}: committed batch {batch_number} "
            f"({len(batch_records)} writes)"
        )
    return len(writes)


def import_dataset(
    db: Any,
    artists: list[dict[str, Any]],
    artworks: list[dict[str, Any]],
    server_timestamp: Any,
    *,
    log: Callable[[str], None] = print,
) -> tuple[int, int]:
    artist_count = import_collection(
        db,
        "artists",
        artists,
        "artistId",
        server_timestamp,
        log=log,
    )
    artwork_count = import_collection(
        db,
        "artworks",
        artworks,
        "artworkId",
        server_timestamp,
        log=log,
    )
    return artist_count, artwork_count


def verify_import(
    db: Any,
    expected_artists: list[dict[str, Any]],
    expected_artworks: list[dict[str, Any]],
) -> list[str]:
    errors: list[str] = []
    artists = _existing_documents(db, "artists")
    artworks = _existing_documents(db, "artworks")

    if len(artists) != EXPECTED_ARTISTS:
        errors.append(f"expected {EXPECTED_ARTISTS} artist documents, found {len(artists)}")
    if len(artworks) != EXPECTED_ARTWORKS:
        errors.append(f"expected {EXPECTED_ARTWORKS} artwork documents, found {len(artworks)}")

    expected_artist_ids = {artist["artistId"] for artist in expected_artists}
    expected_artwork_ids = {artwork["artworkId"] for artwork in expected_artworks}
    expected_by_id = {
        record["artworkId"]: record for record in expected_artworks
    }
    expected_artists_by_id = {
        record["artistId"]: record for record in expected_artists
    }
    if set(artists) != expected_artist_ids:
        errors.append("imported artist IDs do not match the canonical dataset")
    if set(artworks) != expected_artwork_ids:
        errors.append("imported artwork IDs do not match the canonical dataset")

    artist_source_ids = [
        artist.get("sourceArtistId") for artist in artists.values()
    ]
    if len(artist_source_ids) != len(set(artist_source_ids)):
        errors.append("artist sourceArtistId values are not unique")

    for artist_id, artist in artists.items():
        if artist.get("artistId") != artist_id:
            errors.append(f"{artist_id}: artistId does not match document ID")
        if artist.get("schemaVersion") != SCHEMA_VERSION:
            errors.append(f"{artist_id}: schemaVersion must be {SCHEMA_VERSION}")
        if not is_valid_timestamp(artist.get("createdAt")):
            errors.append(f"{artist_id}: createdAt is missing, null, or invalid")
        if not is_valid_timestamp(artist.get("updatedAt")):
            errors.append(f"{artist_id}: updatedAt is missing, null, or invalid")

    special_roles = {
        "met_13008": "Former Attribution",
        "met_239479": "Maker",
    }
    for artwork_id, artwork in artworks.items():
        if artwork.get("artworkId") != artwork_id:
            errors.append(f"{artwork_id}: artworkId does not match document ID")
        if artwork.get("schemaVersion") != SCHEMA_VERSION:
            errors.append(f"{artwork_id}: schemaVersion must be {SCHEMA_VERSION}")
        if not is_valid_timestamp(artwork.get("createdAt")):
            errors.append(f"{artwork_id}: createdAt is missing, null, or invalid")
        if not is_valid_timestamp(artwork.get("updatedAt")):
            errors.append(f"{artwork_id}: updatedAt is missing, null, or invalid")
        if artwork.get("license") != "CC0":
            errors.append(f"{artwork_id}: license must be CC0")
        if artwork.get("isPublicDomain") is not True:
            errors.append(f"{artwork_id}: isPublicDomain must be true")
        if artwork.get("artistId") not in artists:
            errors.append(f"{artwork_id}: artistId has no imported artist")
        else:
            artist = artists[artwork["artistId"]]
            if artwork.get("sourceArtistId") != artist.get("sourceArtistId"):
                errors.append(f"{artwork_id}: sourceArtistId does not match artist")
        if artwork.get("sourceArtistRole") not in SOURCE_ARTIST_ROLES:
            errors.append(f"{artwork_id}: sourceArtistRole is missing or invalid")
        expected = expected_by_id.get(artwork_id)
        if expected is not None and artwork.get("sourceArtistRole") != expected.get(
            "sourceArtistRole"
        ):
            errors.append(
                f"{artwork_id}: sourceArtistRole is not the canonical value"
            )
        if (
            expected is not None
            and expected.get("sourceImageUrl") is not None
            and artwork.get("sourceImageUrl") != expected.get("sourceImageUrl")
        ):
            errors.append(f"{artwork_id}: sourceImageUrl was not preserved")
        expected_role = special_roles.get(artwork_id)
        if expected_role and artwork.get("sourceArtistRole") != expected_role:
            errors.append(
                f"{artwork_id}: sourceArtistRole must be {expected_role}"
            )

    for artwork_id, expected in expected_by_id.items():
        actual = artworks.get(artwork_id)
        if actual is None:
            continue
        for field in ARTWORK_NULLABLE_FIELDS:
            if expected.get(field) is None and actual.get(field) is not None:
                errors.append(f"{artwork_id}: nullable field {field} was not preserved")

    for artist_id, expected in expected_artists_by_id.items():
        actual = artists.get(artist_id)
        if actual is None:
            continue
        for field in ("imageUrl", "website", "biography"):
            if expected.get(field) is None and actual.get(field) is not None:
                errors.append(f"{artist_id}: nullable field {field} was not preserved")

    rembrandt_artworks = [
        artwork for artwork in artworks.values() if artwork.get("artistId") == "artist_rembrandt"
    ]
    rembrandt_ids = {artwork.get("artworkId") for artwork in rembrandt_artworks}
    if "artist_rembrandt" not in artists:
        errors.append("artist_rembrandt is missing")
    else:
        if artists["artist_rembrandt"].get("sourceArtistId") != REMBRANDT_SOURCE_ID:
            errors.append(
                f"artist_rembrandt.sourceArtistId must be {REMBRANDT_SOURCE_ID}"
            )
        if rembrandt_ids != REMBRANDT_ARTWORK_IDS:
            missing = REMBRANDT_ARTWORK_IDS - rembrandt_ids
            unexpected = rembrandt_ids - REMBRANDT_ARTWORK_IDS
            if missing:
                errors.append(
                    "artist_rembrandt is missing imported artworks: "
                    + ", ".join(sorted(missing))
                )
            if unexpected:
                errors.append(
                    "artist_rembrandt has unexpected imported artworks: "
                    + ", ".join(sorted(str(value) for value in unexpected))
                )

    return errors


def _parse_emulator_endpoint(value: str) -> tuple[str, int]:
    """Parse host:port, including bracketed IPv6, and require a loopback host."""
    if not isinstance(value, str) or not value.strip():
        raise EmulatorConfigurationError("emulator host is required")
    value = value.strip()
    if value.startswith("["):
        closing = value.find("]")
        if closing == -1:
            raise EmulatorConfigurationError("invalid bracketed IPv6 emulator host")
        hostname = value[1:closing]
        remainder = value[closing + 1 :]
        if not remainder.startswith(":") or remainder.count(":") != 1:
            raise EmulatorConfigurationError("emulator host must include one port")
        port_text = remainder[1:]
    else:
        if value.count(":") != 1:
            raise EmulatorConfigurationError(
                "emulator host must be host:port; bracket IPv6 addresses"
            )
        hostname, port_text = value.rsplit(":", 1)

    hostname = hostname.strip().lower()
    if hostname not in ALLOWED_EMULATOR_HOSTS:
        raise EmulatorConfigurationError(
            "emulator host must be one of: localhost, 127.0.0.1, ::1"
        )
    if not port_text.isdigit():
        raise EmulatorConfigurationError("emulator port must be numeric")
    port = int(port_text)
    if not 1 <= port <= 65535:
        raise EmulatorConfigurationError("emulator port must be between 1 and 65535")
    return hostname, port


def _check_emulator_environment() -> str:
    host = os.environ.get("FIRESTORE_EMULATOR_HOST", "").strip()
    _parse_emulator_endpoint(host)
    return host


def initialize_emulator_db() -> Any:
    """Initialize only the fixed demo project with an anonymous emulator credential."""
    _check_emulator_environment()
    try:
        from google.auth.credentials import AnonymousCredentials
        from google.auth.exceptions import DefaultCredentialsError
        import firebase_admin
        from firebase_admin import firestore
    except ImportError as exc:
        raise EmulatorConfigurationError(
            "firebase-admin/google-auth are required for emulator mode; "
            "install data/scripts/requirements-import.txt"
        ) from exc

    if firebase_admin._apps:
        raise EmulatorConfigurationError(
            "a Firebase Admin app is already initialized; refusing to reuse it"
        )

    try:
        app = firebase_admin.initialize_app(
            AnonymousCredentials(),
            options={"projectId": DEMO_PROJECT_ID},
        )
        if getattr(app, "project_id", None) != DEMO_PROJECT_ID:
            raise EmulatorConfigurationError(
                "Admin app did not initialize with the fixed demo project"
            )
        return firestore.client(app=app)
    except EmulatorConfigurationError:
        raise
    except (DefaultCredentialsError, ValueError, OSError) as exc:
        raise ImportExecutionError(
            f"Firebase Emulator Admin initialization failed: {exc}"
        ) from exc


def import_to_emulator(
    artists: list[dict[str, Any]],
    artworks: list[dict[str, Any]],
    *,
    db: Any | None = None,
    server_timestamp: Any | None = None,
    log: Callable[[str], None] = print,
) -> None:
    errors = validate_dataset(artworks, artists)
    if errors:
        raise DatasetValidationError("\n".join(errors))

    if db is None:
        db = initialize_emulator_db()

    if server_timestamp is None:
        try:
            from firebase_admin import firestore
        except ImportError as exc:
            raise EmulatorConfigurationError(
                "firebase-admin is required for emulator mode"
            ) from exc
        server_timestamp = firestore.SERVER_TIMESTAMP

    import_dataset(
        db,
        artists,
        artworks,
        server_timestamp,
        log=log,
    )
    verification_errors = verify_import(db, artists, artworks)
    if verification_errors:
        raise ImportVerificationError("\n".join(verification_errors))


def print_dry_run(
    artists: list[dict[str, Any]],
    artworks: list[dict[str, Any]],
    *,
    artists_path: Path,
    artworks_path: Path,
) -> None:
    artist_batches = math.ceil(len(artists) / MAX_BATCH_WRITES)
    artwork_batches = math.ceil(len(artworks) / MAX_BATCH_WRITES)
    print("Firebase import preflight: DRY RUN")
    print(f"  Artists: {len(artists)} from {artists_path}")
    print(f"  Artworks: {len(artworks)} from {artworks_path}")
    print("  Target collections:")
    print("    artists/{artistId}")
    print("    artworks/{artworkId}")
    print("  Schema transformations:")
    print(f"    schemaVersion = {SCHEMA_VERSION}")
    print("    createdAt = server timestamp for new documents")
    print("    createdAt = preserved for existing documents")
    print("    invalid/missing existing createdAt = repaired and logged")
    print("    updatedAt = refreshed server timestamp")
    print("  Import order: artists first, then artworks")
    print(
        f"  Maximum batch size: {MAX_BATCH_WRITES} writes "
        f"(artists: {artist_batches} batch(es), artworks: {artwork_batches} batch(es))"
    )
    print("  Validation: passed")
    print("No Firebase Admin initialization or Firestore connection was made.")


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artists", type=Path, default=DEFAULT_ARTISTS)
    parser.add_argument("--artworks", type=Path, default=DEFAULT_ARTWORKS)
    parser.add_argument(
        "--emulator",
        action="store_true",
        help="Write only to the Firebase Emulator Suite (not Android emulator).",
    )
    args = parser.parse_args(argv)

    try:
        artists = load_records(args.artists)
        artworks = load_records(args.artworks)
        errors = validate_dataset(artworks, artists)
        if errors:
            print("Refusing to import invalid data:")
            for error in errors:
                print(f"  - {error}")
            return 1

        if not args.emulator:
            print_dry_run(
                artists,
                artworks,
                artists_path=args.artists,
                artworks_path=args.artworks,
            )
            return 0

        # Emulator configuration is checked before Admin SDK initialization.
        _check_emulator_environment()
        import_to_emulator(artists, artworks)
        print("Emulator import and verification passed.")
        return 0
    except (
        DatasetValidationError,
        EmulatorConfigurationError,
        ImportExecutionError,
        ImportVerificationError,
        BatchImportError,
        OSError,
        ValueError,
    ) as exc:
        print(f"IMPORT FAILED: {exc}")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

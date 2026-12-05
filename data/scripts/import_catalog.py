"""Validate and optionally import canonical Met/Commons catalog records.

Safety:
- Default mode is validation only.
- ``--apply`` is allowed only with the Firebase Emulator and ``demo-arttaste``.
- Existing documents are skipped; this importer never overwrites by default.
- Commons records must already have a non-Commons delivery ``imageUrl``.

The existing Met seed importer remains the production/demo path for the
120-artwork Met dataset. This tool is intentionally small and source-neutral.
"""

from __future__ import annotations

import argparse
import json
import os
import urllib.parse
from pathlib import Path
from typing import Any, Iterable, Sequence

from met_schema import validate_record

DEFAULT_CATALOG = Path("tools/tmp/commons-canonical-dry-run.json")
DEMO_PROJECT_ID = "demo-arttaste"
MET_IMAGE_HOST = "images.metmuseum.org"
COMMONS_IMAGE_HOSTS = {"upload.wikimedia.org", "commons.wikimedia.org"}


class ImportConfigurationError(RuntimeError):
    """Import configuration or safety validation failed."""


def validate_artist(artist: dict[str, Any]) -> list[str]:
    errors: list[str] = []
    artist_id = artist.get("artistId")
    name = artist.get("name")
    artist_type = artist.get("artistType")
    if not isinstance(artist_id, str) or not artist_id.strip():
        errors.append("artistId is required")
    if not isinstance(name, str) or not name.strip():
        errors.append("name is required")
    if artist_type not in {"individual", "collective", "unknown"}:
        errors.append("artistType must be individual, collective, or unknown")
    if artist.get("schemaVersion") not in (None, 1):
        errors.append("artist schemaVersion must be 1 when present")
    return errors


def validate_delivery_image(artwork: dict[str, Any]) -> list[str]:
    errors: list[str] = []
    image_url = artwork.get("imageUrl")
    source_image_url = artwork.get("sourceImageUrl")
    if not isinstance(image_url, str) or not image_url.strip():
        return ["imageUrl is missing; R2 migration has not produced a delivery URL"]
    parsed = urllib.parse.urlparse(image_url)
    if parsed.scheme != "https" or not parsed.netloc:
        return ["imageUrl must be an absolute HTTPS delivery URL"]
    if source_image_url and image_url == source_image_url:
        errors.append("imageUrl must not be the original source image URL")
    if parsed.netloc in COMMONS_IMAGE_HOSTS:
        errors.append(
            "imageUrl must not be a Commons original URL; use the R2 delivery URL"
        )
    if parsed.netloc == MET_IMAGE_HOST and artwork.get("sourceType") == "wikimedia_commons":
        errors.append("Commons delivery URL must not use the Met image host")
    return errors


def load_catalog(path: Path) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    payload = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(payload, dict):
        raise ImportConfigurationError("catalog must be an object with artworks/artists")
    artworks = payload.get("artworks")
    artists = payload.get("artists")
    if not isinstance(artworks, list) or not isinstance(artists, list):
        raise ImportConfigurationError("catalog must contain artworks and artists lists")
    if not all(isinstance(item, dict) for item in artworks + artists):
        raise ImportConfigurationError("catalog entries must be objects")
    return artworks, artists


def build_plan(
    artworks: Sequence[dict[str, Any]],
    artists: Sequence[dict[str, Any]],
    *,
    existing_artist_ids: Iterable[str] = (),
    existing_artwork_ids: Iterable[str] = (),
    require_delivery_image: bool = False,
    existing_known: bool = False,
) -> dict[str, Any]:
    existing_artists = set(existing_artist_ids)
    existing_artworks = set(existing_artwork_ids)
    errors: list[dict[str, str]] = []
    artist_ids: set[str] = set()
    artwork_ids: set[str] = set()

    valid_artists: list[dict[str, Any]] = []
    for artist in artists:
        artist_id = artist.get("artistId")
        for message in validate_artist(artist):
            errors.append({"artistId": str(artist_id or "<unknown>"), "reason": message})
        if isinstance(artist_id, str):
            if artist_id in artist_ids:
                errors.append({"artistId": artist_id, "reason": "duplicate artist ID"})
                continue
            artist_ids.add(artist_id)
        valid_artists.append(artist)

    valid_artworks: list[dict[str, Any]] = []
    for artwork in artworks:
        artwork_id = artwork.get("artworkId")
        if isinstance(artwork_id, str):
            if artwork_id in artwork_ids:
                errors.append({"artworkId": artwork_id, "reason": "duplicate artwork ID"})
                continue
            artwork_ids.add(artwork_id)
        for message in validate_record(artwork, require_theme=False):
            errors.append(
                {"artworkId": str(artwork_id or "<unknown>"), "reason": message}
            )
        artist_id = artwork.get("artistId")
        if not isinstance(artist_id, str) or artist_id not in artist_ids:
            errors.append(
                {
                    "artworkId": str(artwork_id or "<unknown>"),
                    "reason": "broken artist reference",
                }
            )
        if require_delivery_image:
            for message in validate_delivery_image(artwork):
                errors.append(
                    {"artworkId": str(artwork_id or "<unknown>"), "reason": message}
                )
        valid_artworks.append(artwork)

    artist_plan = [
        {
            "artistId": artist.get("artistId"),
            "status": (
                "existing"
                if artist.get("artistId") in existing_artists
                else ("new" if existing_known else "unknown")
            ),
        }
        for artist in valid_artists
    ]
    artwork_plan = [
        {
            "artworkId": artwork.get("artworkId"),
            "status": (
                "existing"
                if artwork.get("artworkId") in existing_artworks
                else ("new" if existing_known else "unknown")
            ),
            "imageUrl": artwork.get("imageUrl"),
            "pendingDeliveryUrl": not isinstance(artwork.get("imageUrl"), str)
            or not artwork.get("imageUrl").strip(),
        }
        for artwork in valid_artworks
    ]
    return {
        "mode": "apply" if require_delivery_image else "dry-run",
        "existingKnown": existing_known,
        "artists": artist_plan,
        "artworks": artwork_plan,
        "errors": errors,
        "summary": {
            "artists": len(valid_artists),
            "newArtists": sum(1 for item in artist_plan if item["status"] == "new"),
            "existingArtists": sum(
                1 for item in artist_plan if item["status"] == "existing"
            ),
            "unknownArtists": sum(
                1 for item in artist_plan if item["status"] == "unknown"
            ),
            "artworks": len(valid_artworks),
            "newArtworks": sum(1 for item in artwork_plan if item["status"] == "new"),
            "existingArtworks": sum(
                1 for item in artwork_plan if item["status"] == "existing"
            ),
            "unknownArtworks": sum(
                1 for item in artwork_plan if item["status"] == "unknown"
            ),
            "pendingDeliveryUrls": sum(
                1 for item in artwork_plan if item["pendingDeliveryUrl"]
            ),
            "invalid": len(errors),
        },
    }


def _read_existing_ids(db: Any) -> tuple[set[str], set[str]]:
    artist_ids = {document.id for document in db.collection("artists").get()}
    artwork_ids = {document.id for document in db.collection("artworks").get()}
    return artist_ids, artwork_ids


def _emulator_client() -> Any:
    """Create an Emulator-only Admin client; never use ADC."""
    emulator_host = os.environ.get("FIRESTORE_EMULATOR_HOST", "").strip()
    project_id = os.environ.get("ARTTASTE_FIREBASE_PROJECT_ID", "").strip()
    if not emulator_host:
        raise ImportConfigurationError(
            "FIRESTORE_EMULATOR_HOST is required for Emulator import"
        )
    if not project_id:
        raise ImportConfigurationError(
            "ARTTASTE_FIREBASE_PROJECT_ID is required for Emulator import"
        )
    if project_id != DEMO_PROJECT_ID:
        raise ImportConfigurationError(
            f"Emulator import requires project {DEMO_PROJECT_ID}"
        )
    parsed = urllib.parse.urlparse(f"http://{emulator_host}")
    if parsed.hostname not in {"127.0.0.1", "localhost", "::1"}:
        raise ImportConfigurationError("Firestore Emulator host must be loopback")
    if os.environ.get("GOOGLE_APPLICATION_CREDENTIALS"):
        raise ImportConfigurationError(
            "GOOGLE_APPLICATION_CREDENTIALS must be unset for Emulator import"
        )
    try:
        from google.auth.credentials import AnonymousCredentials
        import firebase_admin
        from firebase_admin import firestore
    except ImportError as exc:
        raise ImportConfigurationError(
            "firebase-admin/google-auth are required for Emulator import"
        ) from exc
    if firebase_admin._apps:
        raise ImportConfigurationError("Emulator import requires a fresh Admin app")
    app = firebase_admin.initialize_app(
        AnonymousCredentials(),
        options={"projectId": DEMO_PROJECT_ID},
    )
    return firestore.client(app=app)


def apply_plan(
    db: Any,
    artworks: Sequence[dict[str, Any]],
    artists: Sequence[dict[str, Any]],
) -> dict[str, Any]:
    existing_artist_ids, existing_artwork_ids = _read_existing_ids(db)
    plan = build_plan(
        artworks,
        artists,
        existing_artist_ids=existing_artist_ids,
        existing_artwork_ids=existing_artwork_ids,
        require_delivery_image=True,
        existing_known=True,
    )
    if plan["errors"]:
        return plan

    from firebase_admin import firestore

    batch = db.batch()
    for artist in artists:
        if artist["artistId"] in existing_artist_ids:
            continue
        reference = db.collection("artists").document(artist["artistId"])
        batch.set(
            reference,
            {
                **artist,
                "createdAt": firestore.SERVER_TIMESTAMP,
                "updatedAt": firestore.SERVER_TIMESTAMP,
            },
        )
    for artwork in artworks:
        if artwork["artworkId"] in existing_artwork_ids:
            continue
        reference = db.collection("artworks").document(artwork["artworkId"])
        batch.set(
            reference,
            {
                **artwork,
                "createdAt": firestore.SERVER_TIMESTAMP,
                "updatedAt": firestore.SERVER_TIMESTAMP,
            },
        )
    batch.commit()
    return plan


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--catalog", type=Path, default=DEFAULT_CATALOG)
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--emulator", action="store_true")
    parser.add_argument("--report", type=Path, default=None)
    args = parser.parse_args(argv)

    try:
        artworks, artists = load_catalog(args.catalog)
        if args.apply:
            if not args.emulator:
                raise ImportConfigurationError("--apply requires --emulator")
            db = _emulator_client()
            report = apply_plan(db, artworks, artists)
        else:
            existing_artists: set[str] = set()
            existing_artworks: set[str] = set()
            if args.emulator:
                db = _emulator_client()
                existing_artists, existing_artworks = _read_existing_ids(db)
            report = build_plan(
                artworks,
                artists,
                existing_artist_ids=existing_artists,
                existing_artwork_ids=existing_artworks,
                existing_known=args.emulator,
            )
        if args.report is not None:
            args.report.parent.mkdir(parents=True, exist_ok=True)
            args.report.write_text(
                json.dumps(report, indent=2) + "\n",
                encoding="utf-8",
            )
        print(json.dumps(report["summary"], sort_keys=True))
        return 1 if report["errors"] else 0
    except (ImportConfigurationError, OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"IMPORT FAILED: {exc}")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

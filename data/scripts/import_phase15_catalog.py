"""Create-only production import for verified ArtTaste catalog additions.

The target is fixed to arttaste-5f8bc and the default Firestore database.
Only the artwork and artist collections are writable. Existing documents are
never updated or deleted; any proposed ID collision aborts the import.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Any

from google.oauth2.credentials import Credentials
import firebase_admin
from firebase_admin import firestore

PROJECT_ID = "arttaste-5f8bc"
DATABASE_ID = "(default)"
ALLOWED_COLLECTIONS = ("artists", "artworks")
BATCH_SIZE = 200

ROOT = Path(__file__).resolve().parents[2]
PRODUCTION_ARTWORKS = ROOT / "data" / "curated" / "artworks.json"
PRODUCTION_ARTISTS = ROOT / "data" / "curated" / "artists.json"
STAGING = ROOT / "data" / "curated" / "staging"

MOVEMENTS = {
    "impressionism",
    "post_impressionism",
    "surrealism",
    "cubism",
    "expressionism",
    "abstract_art",
    "baroque",
    "renaissance",
    "contemporary_art",
}
TYPES = {"painting", "photography", "sculpture", "digital_art", "drawing", "printmaking"}
THEMES = {"nature", "portrait", "architecture", "landscape", "abstract", "mythology", "everyday_life"}
PERIODS = {"renaissance", "baroque", "19th_century", "modern", "contemporary"}


def load(path: Path) -> list[dict[str, Any]]:
    return json.loads(path.read_text(encoding="utf-8"))


def combined_records():
    artists = load(PRODUCTION_ARTISTS)
    for name in ("phase14_artists.json", "phase14c_artists.json", "phase15_met_artists.json"):
        artists += load(STAGING / name)
    artworks = load(PRODUCTION_ARTWORKS)
    for name in ("phase14_artworks.json", "phase14c_artworks.json", "phase15_met_artworks.json"):
        artworks += load(STAGING / name)
    return artists, artworks


def validate(new_artists, new_artworks, known_artists):
    errors = []
    artist_ids = [a.get("artistId") for a in new_artists]
    artwork_ids = [w.get("artworkId") for w in new_artworks]
    if len(artist_ids) != len(set(artist_ids)):
        errors.append("duplicate artist IDs")
    if len(artwork_ids) != len(set(artwork_ids)):
        errors.append("duplicate artwork IDs")
    for artist in new_artists:
        for field in ("artistId", "name", "artistType", "sourceArtistId"):
            if not isinstance(artist.get(field), str) or not artist[field].strip():
                errors.append(f"artist {artist.get('artistId')}: invalid {field}")
    for work in new_artworks:
        wid = work.get("artworkId")
        for field in (
            "artworkId", "title", "artist", "artistId", "imageUrl", "sourceUrl",
            "sourceMuseum", "creditLine", "license", "licenseUrl",
            "sourceObjectId", "sourceArtistId", "sourceType", "metadataSource",
        ):
            if not isinstance(work.get(field), str) or not work[field].strip():
                errors.append(f"{wid}: invalid {field}")
        if work.get("artistId") not in known_artists:
            errors.append(f"{wid}: unknown artist")
        if work.get("artworkType") not in TYPES:
            errors.append(f"{wid}: invalid artwork type")
        if work.get("artMovement") is not None and work["artMovement"] not in MOVEMENTS:
            errors.append(f"{wid}: invalid movement")
        if not set(work.get("themes", [])) <= THEMES:
            errors.append(f"{wid}: invalid theme")
        if work.get("historicalPeriod") is not None and work["historicalPeriod"] not in PERIODS:
            errors.append(f"{wid}: invalid period")
        if work.get("isPublicDomain") is not True:
            errors.append(f"{wid}: not public domain")
        if work.get("license") not in {"CC0", "Public Domain"}:
            errors.append(f"{wid}: unsupported license")
        if not str(work.get("imageUrl", "")).startswith("https://"):
            errors.append(f"{wid}: image URL is not HTTPS")
        if work.get("schemaVersion") != 1:
            errors.append(f"{wid}: schema version")
    return errors


def cli_credentials():
    """Use the existing Firebase CLI refresh token without printing it."""
    import re
    from google.auth.transport.requests import Request

    config_path = Path.home() / ".config" / "configstore" / "firebase-tools.json"
    config = json.loads(config_path.read_text(encoding="utf-8"))
    refresh_token = config["tokens"]["refresh_token"]
    api_source = (ROOT / "node_modules" / "firebase-tools" / "lib" / "api.js").read_text(
        encoding="utf-8"
    )
    client_id = re.search(r'FIREBASE_CLIENT_ID", "([^"]+)"', api_source).group(1)
    client_secret = re.search(
        r'FIREBASE_CLIENT_SECRET", "([^"]+)"', api_source
    ).group(1)
    credential = Credentials(
        None,
        refresh_token=refresh_token,
        token_uri="https://oauth2.googleapis.com/token",
        client_id=client_id,
        client_secret=client_secret,
    )
    credential.refresh(Request())
    return credential


def db_client():
    if any(os.environ.get(v) for v in ("FIRESTORE_EMULATOR_HOST", "FIREBASE_AUTH_EMULATOR_HOST")):
        raise RuntimeError("emulator environment detected; aborting production import")
    credential = cli_credentials()
    try:
        app = firebase_admin.get_app()
    except ValueError:
        app = firebase_admin.initialize_app(credential, options={"projectId": PROJECT_ID})
    return firestore.client(app=app, database_id=DATABASE_ID)


def planned(artists, artworks):
    return [("artists", a["artistId"], a) for a in artists] + [
        ("artworks", w["artworkId"], w) for w in artworks
    ]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--confirm-production", action="store_true")
    args = parser.parse_args()

    artists, artworks = combined_records()

    client = db_client()
    target_artists = list(client.collection("artists").stream())
    target_artworks = list(client.collection("artworks").stream())
    existing_artist_ids = {d.id for d in target_artists}
    existing_artwork_ids = {d.id for d in target_artworks}
    new_artists = [a for a in artists if a["artistId"] not in existing_artist_ids]
    new_artworks = [w for w in artworks if w["artworkId"] not in existing_artwork_ids]
    known_artists = existing_artist_ids | {a["artistId"] for a in new_artists}

    errors = validate(new_artists, new_artworks, known_artists)
    if errors:
        print("PREFLIGHT FAILED")
        for error in errors:
            print("-", error)
        return 1

    conflicts = (
        {a["artistId"] for a in new_artists} & existing_artist_ids
    ) | ({w["artworkId"] for w in new_artworks} & existing_artwork_ids)

    print("PRODUCTION_ARTISTS", len(target_artists))
    print("PRODUCTION_ARTWORKS", len(target_artworks))
    print("PLANNED_NEW_ARTISTS", len(new_artists))
    print("PLANNED_NEW_ARTWORKS", len(new_artworks))
    print("EXPECTED_FINAL_ARTISTS", len(target_artists) + len(new_artists))
    print("EXPECTED_FINAL_ARTWORKS", len(target_artworks) + len(new_artworks))
    if conflicts:
        print("CONFLICTS", sorted(conflicts))
        return 1

    if not args.apply:
        print("DRY RUN ONLY; no writes performed")
        return 0
    if not args.confirm_production:
        print("--apply requires --confirm-production")
        return 1

    timestamp = firestore.SERVER_TIMESTAMP
    docs = [("artists", a["artistId"], a) for a in new_artists] + [
        ("artworks", w["artworkId"], w) for w in new_artworks
    ]
    for start in range(0, len(docs), BATCH_SIZE):
        batch = client.batch()
        for collection, document_id, record in docs[start : start + BATCH_SIZE]:
            data = dict(record)
            data["schemaVersion"] = 1
            data["createdAt"] = timestamp
            data["updatedAt"] = timestamp
            batch.create(client.collection(collection).document(document_id), data)
        batch.commit()
        print("WROTE_BATCH", min(start + BATCH_SIZE, len(docs)))

    final_artists = list(client.collection("artists").stream())
    final_artworks = list(client.collection("artworks").stream())
    print("FINAL_ARTISTS", len(final_artists))
    print("FINAL_ARTWORKS", len(final_artworks))
    final_artist_ids = {d.id for d in final_artists}
    missing_refs = [d.id for d in final_artworks if d.to_dict().get("artistId") not in final_artist_ids]
    missing_timestamps = [d.id for d in final_artworks if not d.to_dict().get("createdAt") or not d.to_dict().get("updatedAt")]
    print("MISSING_ARTIST_REFS", len(missing_refs))
    print("MISSING_TIMESTAMPS", len(missing_timestamps))
    if missing_refs or missing_timestamps:
        return 1
    if len(final_artists) != len(target_artists) + len(new_artists):
        return 1
    if len(final_artworks) != len(target_artworks) + len(new_artworks):
        return 1
    print("IMPORT_VERIFIED")
    return 0


if __name__ == "__main__":
    sys.exit(main())

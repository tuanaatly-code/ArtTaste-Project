"""Build a dry-run canonical representation for the Commons pilot.

This adapter is deliberately separate from the Met canonical dataset. It:
- reads the 15-record Commons image-migration manifest;
- excludes artwork types that ArtTaste does not support;
- validates license/provenance and canonical fields;
- emits deterministic, separate artwork/artist JSON for review.

It never downloads images, writes Firestore, or modifies the Met dataset.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import unicodedata
from pathlib import Path
from typing import Any, Sequence

from met_schema import ARTWORK_TYPES, COMMONS_LICENSES, validate_record

DEFAULT_MANIFEST = Path("data/pilots/commons_contemporary_pilot.json")
DEFAULT_OUTPUT = Path("data/pilots/commons_canonical_dry_run.json")
ARTWORK_ID_PATTERN = re.compile(r"^commons_[a-z0-9_]+$")
ARTIST_ID_PATTERN = re.compile(r"^artist_[a-z0-9_]+$")


class AdapterError(RuntimeError):
    """A manifest record cannot be adapted safely."""


def slugify(value: str) -> str:
    normalized = unicodedata.normalize("NFKD", value)
    ascii_text = normalized.encode("ascii", "ignore").decode("ascii")
    slug = re.sub(r"[^a-zA-Z0-9]+", "_", ascii_text).strip("_").lower()
    return slug or "unknown"


def deterministic_id(prefix: str, provided: Any, fallback: str) -> str:
    """Use a valid provided ID or derive a stable ID from source text."""
    if isinstance(provided, str) and re.match(
        rf"^{re.escape(prefix)}[a-z0-9_]+$", provided
    ):
        return provided
    digest = hashlib.sha1(fallback.encode("utf-8")).hexdigest()[:8]
    return f"{prefix}{slugify(fallback)[:60]}_{digest}"


def _required(candidate: dict[str, Any], field: str) -> str:
    value = candidate.get(field)
    if not isinstance(value, str) or not value.strip():
        raise AdapterError(f"{field} is required")
    return value.strip()


def convert_candidate(candidate: dict[str, Any]) -> tuple[dict[str, Any], dict[str, Any]]:
    """Convert one eligible image-migration candidate into canonical records."""
    artwork_type = candidate.get("artworkType")
    if artwork_type not in ARTWORK_TYPES:
        raise AdapterError(
            f"unsupported or missing artworkType: {artwork_type!r}"
        )

    artwork_id = deterministic_id(
        "commons_",
        candidate.get("artworkId"),
        _required(candidate, "sourceFileId"),
    )
    artist_name = _required(candidate, "artist")
    artist_id = deterministic_id(
        "artist_",
        candidate.get("artistId"),
        artist_name,
    )

    source_url = _required(candidate, "sourceUrl")
    source_image_url = _required(candidate, "sourceImageUrl")
    source_file_id = _required(candidate, "sourceFileId")
    license_name = _required(candidate, "license")
    license_url = _required(candidate, "licenseUrl")
    attribution = _required(candidate, "attribution")
    credit_line = _required(candidate, "creditLine")
    source_museum = _required(candidate, "sourceMuseum")
    metadata_source = _required(candidate, "metadataSource")

    if license_name not in COMMONS_LICENSES:
        raise AdapterError(f"unsupported Commons license: {license_name}")
    if license_url.rstrip("/") != COMMONS_LICENSES[license_name].rstrip("/"):
        raise AdapterError("licenseUrl does not match the license")

    for field in ("redistributionAllowed", "commercialUseAllowed"):
        if candidate.get(field) is not True:
            raise AdapterError(f"{field} must be true")
    share_alike = candidate.get("shareAlike")
    if not isinstance(share_alike, bool) or share_alike != (license_name != "CC0"):
        raise AdapterError("shareAlike does not match the license")
    if not isinstance(candidate.get("imageModified"), bool):
        raise AdapterError("imageModified must be a boolean")

    artwork = {
        "artworkId": artwork_id,
        "artistId": artist_id,
        "artist": artist_name,
        "title": _required(candidate, "title"),
        "imageUrl": None,
        "sourceImageUrl": source_image_url,
        "sourceType": "wikimedia_commons",
        "sourceUrl": source_url,
        "sourceFileId": source_file_id,
        "sourceObjectId": None,
        "sourceArtistId": None,
        "sourceArtistRole": None,
        "license": license_name,
        "licenseUrl": license_url,
        "attribution": attribution,
        "creditLine": credit_line,
        "sourceMuseum": source_museum,
        "metadataSource": metadata_source,
        "redistributionAllowed": True,
        "commercialUseAllowed": True,
        "shareAlike": share_alike,
        "imageModified": candidate["imageModified"],
        "isPublicDomain": license_name == "CC0",
        "isSponsored": False,
        "artworkType": artwork_type,
        "creationDate": candidate.get("creationDate"),
        "description": None,
        "artMovement": None,
        "historicalPeriod": None,
        "colors": [],
        "themes": [],
        "schemaVersion": 1,
    }
    artist = {
        "artistId": artist_id,
        "name": artist_name,
        "biography": None,
        "imageUrl": None,
        "website": None,
        "artistType": "unknown",
        "sourceArtistId": None,
        "schemaVersion": 1,
    }
    return artwork, artist


def build_pilot(manifest: dict[str, Any]) -> dict[str, Any]:
    candidates = manifest.get("candidates")
    if not isinstance(candidates, list):
        raise AdapterError("manifest must contain a candidates list")

    excluded: list[dict[str, str]] = []
    invalid: list[dict[str, str]] = []
    artworks: list[dict[str, Any]] = []
    artists_by_id: dict[str, dict[str, Any]] = {}
    artwork_ids: set[str] = set()
    duplicate_artwork_ids: list[str] = []
    duplicate_artist_ids: set[str] = set()

    for candidate in candidates:
        if not isinstance(candidate, dict):
            invalid.append({"artworkId": "<unknown>", "reason": "not an object"})
            continue
        artwork_type = candidate.get("artworkType")
        if artwork_type not in ARTWORK_TYPES:
            excluded.append(
                {
                    "artworkId": str(candidate.get("artworkId") or "<unknown>"),
                    "reason": f"unsupported or missing artworkType: {artwork_type!r}",
                }
            )
            continue
        try:
            artwork, artist = convert_candidate(candidate)
        except AdapterError as exc:
            invalid.append(
                {
                    "artworkId": str(candidate.get("artworkId") or "<unknown>"),
                    "reason": str(exc),
                }
            )
            continue

        errors = validate_record(artwork, require_theme=False)
        if errors:
            invalid.append(
                {
                    "artworkId": artwork["artworkId"],
                    "reason": "; ".join(errors),
                }
            )
            continue

        if artwork["artworkId"] in artwork_ids:
            duplicate_artwork_ids.append(artwork["artworkId"])
            continue
        artwork_ids.add(artwork["artworkId"])

        existing_artist = artists_by_id.get(artist["artistId"])
        if existing_artist is not None and existing_artist["name"] != artist["name"]:
            duplicate_artist_ids.add(artist["artistId"])
            invalid.append(
                {
                    "artworkId": artwork["artworkId"],
                    "reason": "artist ID collision with a different artist name",
                }
            )
            continue
        artists_by_id[artist["artistId"]] = artist
        artworks.append(artwork)

    # Validate that every artwork reference resolves after all artists are known.
    broken_refs = sorted(
        artwork["artworkId"]
        for artwork in artworks
        if artwork["artistId"] not in artists_by_id
    )
    if broken_refs:
        for artwork_id in broken_refs:
            invalid.append(
                {
                    "artworkId": artwork_id,
                    "reason": "broken artist reference",
                }
            )
        artworks = [
            artwork
            for artwork in artworks
            if artwork["artistId"] in artists_by_id
        ]

    artworks.sort(key=lambda item: item["artworkId"])
    artists = [artists_by_id[key] for key in sorted(artists_by_id)]
    return {
        "schemaVersion": 1,
        "pilotId": manifest.get("pilotId"),
        "source": "wikimedia_commons",
        "summary": {
            "manifestRecords": len(candidates),
            "eligibleArtworks": len(artworks),
            "eligibleArtists": len(artists),
            "excluded": len(excluded),
            "invalid": len(invalid),
            "duplicateArtworkIds": len(duplicate_artwork_ids),
            "duplicateArtistIds": len(duplicate_artist_ids),
            "brokenArtistReferences": len(broken_refs),
        },
        "artworks": artworks,
        "artists": artists,
        "excluded": excluded,
        "invalid": invalid,
        "duplicateArtworkIds": sorted(set(duplicate_artwork_ids)),
        "duplicateArtistIds": sorted(duplicate_artist_ids),
    }


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    parser.add_argument("--output", type=Path, default=None)
    args = parser.parse_args(argv)

    try:
        manifest = json.loads(args.manifest.read_text(encoding="utf-8"))
        report = build_pilot(manifest)
        if args.output is not None:
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(
                json.dumps(report, indent=2) + "\n",
                encoding="utf-8",
            )
        print(json.dumps(report["summary"], sort_keys=True))
        if report["excluded"]:
            print("EXCLUDED:")
            for item in report["excluded"]:
                print(f"- {item['artworkId']}: {item['reason']}")
        return 1 if report["summary"]["invalid"] else 0
    except (AdapterError, OSError, ValueError) as exc:
        print(f"ADAPTER FAILED: {exc}")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

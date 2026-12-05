"""Validate the curated sample independently of Firebase and Flutter.

Examples:
    python data/scripts/validate_dataset.py
    python data/scripts/validate_dataset.py --check-images
"""

from __future__ import annotations

import argparse
import csv
import io
import json
import urllib.error
import urllib.request
from collections import Counter
from pathlib import Path
from typing import Any

from PIL import Image

from met_schema import SOURCE_ARTIST_ROLES, validate_record

DEFAULT_CSV = Path("data/curated/artworks_sample.csv")
DEFAULT_JSON = Path("data/curated/artworks_sample.json")
DEFAULT_ARTISTS = Path("data/curated/artists_sample.json")
USER_AGENT = "ArtTasteDataset/0.1 (student project)"
MAX_IMAGE_BYTES = 15 * 1024 * 1024


def parse_bool(value: Any) -> bool:
    if isinstance(value, bool):
        return value
    return str(value).strip().lower() == "true"


def parse_list(value: Any) -> list[str]:
    if isinstance(value, list):
        return value
    if value is None:
        return []
    return [part.strip() for part in str(value).split("|") if part.strip()]


def csv_record(row: dict[str, str]) -> dict[str, Any]:
    record: dict[str, Any] = dict(row)
    record["colors"] = parse_list(row.get("colors"))
    record["themes"] = parse_list(row.get("themes"))
    record["isSponsored"] = parse_bool(row.get("isSponsored"))
    record["isPublicDomain"] = parse_bool(row.get("isPublicDomain"))
    return record


def load_csv(path: Path) -> list[dict[str, Any]]:
    with path.open(encoding="utf-8", newline="") as handle:
        return [csv_record(row) for row in csv.DictReader(handle)]


def load_json(path: Path) -> list[dict[str, Any]]:
    payload = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(payload, list):
        raise ValueError(f"{path} must contain a JSON array")
    return payload


def check_image(url: str) -> str | None:
    request = urllib.request.Request(
        url,
        headers={"User-Agent": USER_AGENT, "Accept": "image/*"},
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            content_type = response.headers.get_content_type()
            if not content_type.startswith("image/"):
                return f"unexpected content type: {content_type}"
            data = response.read(MAX_IMAGE_BYTES + 1)
            if not data:
                return "empty image response"
            if len(data) > MAX_IMAGE_BYTES:
                return "image exceeds size limit"
        with Image.open(io.BytesIO(data)) as image:
            image.verify()
    except (urllib.error.URLError, TimeoutError, ValueError, OSError) as exc:
        return str(exc)
    return None


def compare_csv_json(csv_records: list[dict[str, Any]], json_records: list[dict[str, Any]]) -> list[str]:
    errors: list[str] = []
    csv_by_id = {record["artworkId"]: record for record in csv_records}
    json_by_id = {record["artworkId"]: record for record in json_records}
    if set(csv_by_id) != set(json_by_id):
        errors.append("CSV and JSON contain different artwork IDs")

    for artwork_id in sorted(set(csv_by_id) & set(json_by_id)):
        csv_record_value = csv_by_id[artwork_id]
        json_record_value = json_by_id[artwork_id]
        for field in ("colors", "themes"):
            if parse_list(csv_record_value.get(field)) != json_record_value.get(field):
                errors.append(f"{artwork_id}: {field} differs between CSV and JSON")
        for field in (
            "artworkId",
            "artistId",
            "sourceArtistId",
            "sourceArtistRole",
            "license",
        ):
            if str(csv_record_value.get(field) or "") != str(
                json_record_value.get(field) or ""
            ):
                errors.append(f"{artwork_id}: {field} differs between CSV and JSON")
        for field in ("isSponsored", "isPublicDomain"):
            if csv_record_value.get(field) != json_record_value.get(field):
                errors.append(f"{artwork_id}: {field} differs between CSV and JSON")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, default=DEFAULT_CSV)
    parser.add_argument("--json", type=Path, default=DEFAULT_JSON)
    parser.add_argument("--artists", type=Path, default=DEFAULT_ARTISTS)
    parser.add_argument("--check-images", action="store_true")
    parser.add_argument("--report", type=Path, default=None)
    parser.add_argument("--min-count", type=int, default=15)
    parser.add_argument("--max-count", type=int, default=20)
    parser.add_argument("--expected-artists", type=int, default=None)
    parser.add_argument("--require-source-role", action="store_true")
    args = parser.parse_args()

    errors: list[str] = []
    csv_records = load_csv(args.csv)
    json_records = load_json(args.json)
    errors.extend(compare_csv_json(csv_records, json_records))

    seen_ids: set[str] = set()
    seen_objects: set[str] = set()
    image_errors: list[dict[str, str]] = []

    for record in json_records:
        artwork_id = record.get("artworkId", "<missing>")
        if artwork_id in seen_ids:
            errors.append(f"{artwork_id}: duplicate artworkId")
        seen_ids.add(artwork_id)

        source_object_id = record.get("sourceObjectId")
        if source_object_id in seen_objects:
            errors.append(f"{artwork_id}: duplicate sourceObjectId")
        seen_objects.add(source_object_id)

        errors.extend(f"{artwork_id}: {message}" for message in validate_record(record, require_theme=True))

        if args.check_images:
            image_error = check_image(record.get("imageUrl", ""))
            if image_error:
                image_errors.append({"artworkId": artwork_id, "error": image_error})
                errors.append(f"{artwork_id}: image check failed: {image_error}")

    artists = load_json(args.artists)
    artist_ids: set[str] = set()
    source_artist_id_counts: Counter[str] = Counter()
    for artist in artists:
        artist_id = artist.get("artistId")
        if artist_id in artist_ids:
            errors.append(f"{artist_id}: duplicate artistId")
        if artist_id:
            artist_ids.add(artist_id)
        source_artist_id = artist.get("sourceArtistId")
        if source_artist_id:
            source_artist_id_counts[str(source_artist_id)] += 1
    for source_artist_id, count in source_artist_id_counts.items():
        if count > 1:
            errors.append(
                f"sourceArtistId {source_artist_id} appears in {count} artist records"
            )

    artist_work_counts: Counter[str] = Counter()
    for record in json_records:
        artwork_id = record.get("artworkId")
        artist_id = record.get("artistId")
        if artist_id not in artist_ids:
            errors.append(f"{artwork_id}: artistId has no artist record")
        else:
            artist_work_counts[str(artist_id)] += 1

        source_artist_id = record.get("sourceArtistId")
        source_artist_role = record.get("sourceArtistRole")
        if args.require_source_role:
            if source_artist_id is None:
                errors.append(f"{artwork_id}: sourceArtistId is required")
            if source_artist_role not in SOURCE_ARTIST_ROLES:
                errors.append(f"{artwork_id}: sourceArtistRole is required and valid")
            if record.get("license") != "CC0":
                errors.append(f"{artwork_id}: canonical license must be CC0")
        if source_artist_id and artist_id in artist_ids:
            artist = next(
                (a for a in artists if a.get("artistId") == artist_id),
                {},
            )
            if str(artist.get("sourceArtistId") or "") != str(source_artist_id):
                errors.append(
                    f"{artwork_id}: sourceArtistId does not match artist {artist_id}"
                )

    for artist in artists:
        artist_id = artist.get("artistId")
        if not artist_work_counts[artist_id]:
            errors.append(f"{artist_id}: artist has no artwork")

    if args.expected_artists is not None and len(artists) != args.expected_artists:
        errors.append(
            f"dataset must contain exactly {args.expected_artists} artists, "
            f"found {len(artists)}"
        )

    if not args.min_count <= len(json_records) <= args.max_count:
        errors.append(
            f"dataset must contain {args.min_count}-{args.max_count} records, "
            f"found {len(json_records)}"
        )

    artist_counts = Counter(record.get("artistId") for record in json_records)
    artist_work_distribution = Counter(artist_counts.values())
    missing_fields = {
        field: sum(
            1
            for record in json_records
            if record.get(field) in (None, "", [])
        )
        for field in (
            "title",
            "artist",
            "imageUrl",
            "description",
            "creationDate",
            "artMovement",
            "artworkType",
            "colors",
            "themes",
            "historicalPeriod",
            "creditLine",
            "license",
            "sourceUrl",
            "sourceArtistId",
            "sourceArtistRole",
        )
    }

    report = {
        "artworkCount": len(json_records),
        "artistCount": len(artists),
        "artistWorkDistribution": dict(sorted(artist_work_distribution.items())),
        "artistsWith3to5Works": sum(
            1 for count in artist_counts.values() if 3 <= count <= 5
        ),
        "byMovement": dict(Counter(record.get("artMovement") or "unmapped" for record in json_records)),
        "byType": dict(Counter(record.get("artworkType") for record in json_records)),
        "byPeriod": dict(Counter(record.get("historicalPeriod") or "unmapped" for record in json_records)),
        "missingFields": missing_fields,
        "publicDomainCount": sum(1 for record in json_records if record.get("isPublicDomain") is True),
        "licenseCounts": dict(Counter(record.get("license") for record in json_records)),
        "sourceAttributionCount": sum(
            1
            for record in json_records
            if record.get("sourceMuseum")
            and record.get("sourceUrl")
            and record.get("creditLine")
            and record.get("imageUrl")
        ),
        "imagesChecked": len(json_records) if args.check_images else 0,
        "imagesDecoded": (
            len(json_records) - len(image_errors) if args.check_images else 0
        ),
        "imageErrors": image_errors,
        "errors": errors,
    }

    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(json.dumps(report, indent=2, ensure_ascii=False))
    if errors:
        print(f"VALIDATION FAILED: {len(errors)} error(s)")
        return 1
    print("VALIDATION PASSED")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

"""Select a small, balanced Met sample from the Open Access CSV.

This step does not touch Firebase and does not download images. It produces
candidate object IDs that the image/metadata validation step will inspect.
"""

from __future__ import annotations

import argparse
import csv
import json
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any

from met_schema import (
    clean,
    load_artist_movements,
    make_artist_id,
    map_artwork_type,
    map_period_from_dates,
    map_themes,
    movement_date_is_compatible,
    now_utc_iso,
    parse_tags,
)

DEFAULT_CSV = Path("data/raw/MetObjects.csv")
DEFAULT_MAPPING = Path("data/curated/artist_movements.csv")
DEFAULT_OUT = Path("data/raw/sample_candidates.json")


def is_true(value: str | None) -> bool:
    return (value or "").strip().lower() == "true"


def has_rights_restriction(value: str | None) -> bool:
    text = (value or "").lower()
    return "©" in text or "copyright" in text or "rights reserved" in text


def select_candidates(
    csv_path: Path,
    mapping_path: Path,
    *,
    limit: int,
    max_per_artist: int,
) -> dict[str, Any]:
    movements = load_artist_movements(str(mapping_path))
    candidates: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    artist_counts: Counter[str] = Counter()
    rejected = Counter()

    with csv_path.open(encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        for row in reader:
            if not is_true(row.get("Is Public Domain")):
                continue

            object_id = clean(row.get("Object ID"))
            title = clean(row.get("Title"))
            artist = clean(row.get("Artist Display Name"))
            if not object_id or not object_id.isdigit() or not title or not artist:
                rejected["missing_required_metadata"] += 1
                continue
            if artist not in movements:
                rejected["artist_not_in_reviewed_mapping"] += 1
                continue
            if has_rights_restriction(row.get("Rights and Reproduction")):
                rejected["rights_restriction"] += 1
                continue

            classification = clean(row.get("Classification"))
            object_name = clean(row.get("Object Name"))
            medium = clean(row.get("Medium"))
            artwork_type = map_artwork_type(classification, object_name, medium)
            if artwork_type is None:
                rejected["unsupported_artwork_type"] += 1
                continue

            object_date = clean(row.get("Object Date"))
            begin_date = clean(row.get("Object Begin Date"))
            end_date = clean(row.get("Object End Date"))
            period = map_period_from_dates(object_date, begin_date, end_date)
            if period is None:
                rejected["unknown_historical_period"] += 1
                continue

            movement = movements[artist]
            if not movement_date_is_compatible(movement, begin_date, object_date, end_date):
                rejected["movement_date_mismatch"] += 1
                continue

            tags = parse_tags(row.get("Tags"))
            themes = map_themes(tags)
            if not themes:
                rejected["no_verified_theme_tag"] += 1
                continue

            constituent_id = clean(row.get("Constituent ID"))
            if constituent_id and ("|" in constituent_id or ";" in constituent_id):
                rejected["multiple_artists"] += 1
                continue

            if artist_counts[artist] >= max_per_artist:
                rejected["artist_limit"] += 1
                continue

            artwork_id = f"met_{object_id}"
            if artwork_id in seen_ids:
                rejected["duplicate_object_id"] += 1
                continue
            seen_ids.add(artwork_id)
            artist_counts[artist] += 1

            candidates.append(
                {
                    "artworkId": artwork_id,
                    "sourceObjectId": object_id,
                    "title": title,
                    "artist": artist,
                    "artistId": make_artist_id(artist),
                    "artistBio": clean(row.get("Artist Display Bio")),
                    "sourceArtistId": constituent_id if constituent_id and constituent_id.isdigit() else None,
                    "classification": classification,
                    "objectName": object_name,
                    "medium": medium,
                    "creationDate": object_date,
                    "objectBeginDate": begin_date,
                    "objectEndDate": end_date,
                    "artworkType": artwork_type,
                    "artMovement": movement,
                    "historicalPeriod": period,
                    "tags": tags,
                    "themes": themes,
                    "creditLine": clean(row.get("Credit Line")),
                    "department": clean(row.get("Department")),
                    "sourceUrl": f"https://www.metmuseum.org/art/collection/search/{object_id}",
                }
            )

    groups: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for candidate in candidates:
        key = f"{candidate['artworkType']}:{candidate['artMovement'] or 'unmapped'}"
        groups[key].append(candidate)

    group_counts = {key: len(value) for key, value in groups.items()}

    selected: list[dict[str, Any]] = []
    keys = sorted(groups)
    while len(selected) < limit:
        added = False
        for key in keys:
            if len(selected) >= limit:
                break
            if groups[key]:
                selected.append(groups[key].pop(0))
                added = True
        if not added:
            break

    return {
        "generatedAt": now_utc_iso(),
        "source": "Met Open Access CSV",
        "csvPath": str(csv_path),
        "mappingPath": str(mapping_path),
        "selection": {
            "limit": limit,
            "maxPerArtist": max_per_artist,
            "candidateCount": len(candidates),
            "selectedCount": len(selected),
            "groupCounts": group_counts,
            "rejections": dict(rejected),
        },
        "candidates": selected,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, default=DEFAULT_CSV)
    parser.add_argument("--mapping", type=Path, default=DEFAULT_MAPPING)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--limit", type=int, default=50)
    parser.add_argument("--max-per-artist", type=int, default=4)
    args = parser.parse_args()

    if not args.csv.exists():
        parser.error(f"CSV not found: {args.csv}")

    payload = select_candidates(
        args.csv,
        args.mapping,
        limit=args.limit,
        max_per_artist=args.max_per_artist,
    )
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    summary = payload["selection"]
    print(f"Selected {summary['selectedCount']} candidates from {summary['candidateCount']} eligible rows")
    print("Groups:", summary["groupCounts"])
    print("Rejections:", summary["rejections"])
    print(f"Written to {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

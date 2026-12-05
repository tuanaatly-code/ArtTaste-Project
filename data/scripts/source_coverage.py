"""Report what the Met Open Access CSV can supply for each app movement.

This is a source-coverage report, not a replacement for the full validator.
It ignores images but applies the same type/date/theme filters used by the
selection pipeline.
"""

from __future__ import annotations

import argparse
import csv
import json
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any

from met_schema import (
    MOVEMENTS,
    clean,
    load_artist_movements,
    map_artwork_type,
    map_period_from_dates,
    map_themes,
    movement_date_is_compatible,
    now_utc_iso,
    parse_tags,
)

DEFAULT_CSV = Path("data/raw/MetObjects.csv")
DEFAULT_MAPPING = Path("data/curated/artist_movements.csv")
DEFAULT_OUT = Path("data/reports/source_coverage.json")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, default=DEFAULT_CSV)
    parser.add_argument("--mapping", type=Path, default=DEFAULT_MAPPING)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()

    movements = load_artist_movements(str(args.mapping))
    row_count = 0
    public_domain_rows = 0
    mapped_artist_rows = 0
    metadata_eligible_rows = 0
    by_movement_type: dict[str, Counter[str]] = defaultdict(Counter)
    by_artist: Counter[str] = Counter()
    artist_eligible: Counter[str] = Counter()
    tag_matches: dict[str, Counter[str]] = {
        "cubism": Counter(),
        "surrealism": Counter(),
        "abstract": Counter(),
        "contemporary": Counter(),
    }

    with args.csv.open(encoding="utf-8-sig", newline="") as handle:
        for row in csv.DictReader(handle):
            row_count += 1
            if (row.get("Is Public Domain") or "").strip().lower() != "true":
                continue
            public_domain_rows += 1

            tags = parse_tags(row.get("Tags"))
            lower_tags = {tag.lower() for tag in tags}
            for term in tag_matches:
                if any(term in tag for tag in lower_tags):
                    tag_matches[term]["rows"] += 1

            artist = clean(row.get("Artist Display Name"))
            if not artist or artist not in movements:
                continue
            mapped_artist_rows += 1
            by_artist[artist] += 1

            artwork_type = map_artwork_type(
                row.get("Classification"),
                row.get("Object Name"),
                row.get("Medium"),
            )
            if artwork_type is None:
                continue
            object_date = clean(row.get("Object Date"))
            begin_date = clean(row.get("Object Begin Date"))
            end_date = clean(row.get("Object End Date"))
            period = map_period_from_dates(object_date, begin_date, end_date)
            if period is None:
                continue
            if not movement_date_is_compatible(
                movements[artist], begin_date, object_date, end_date
            ):
                continue
            if not map_themes(tags):
                continue

            metadata_eligible_rows += 1
            artist_eligible[artist] += 1
            movement = movements[artist] or "unmapped"
            by_movement_type[movement][artwork_type] += 1

    target_movements = {
        "cubism",
        "surrealism",
        "abstract_art",
        "contemporary_art",
    }
    movement_report: dict[str, Any] = {}
    for movement in sorted(MOVEMENTS):
        type_counts = by_movement_type.get(movement, Counter())
        movement_report[movement] = {
            "eligibleRows": sum(type_counts.values()),
            "byType": dict(type_counts),
            "isTargetGapCandidate": movement in target_movements,
        }

    unmapped = by_movement_type.get("unmapped", Counter())
    report = {
        "generatedAt": now_utc_iso(),
        "source": "Met Open Access CSV",
        "csvRows": row_count,
        "publicDomainRows": public_domain_rows,
        "mappedArtistRows": mapped_artist_rows,
        "metadataEligibleRows": metadata_eligible_rows,
        "movementCoverage": movement_report,
        "unmappedCoverage": {
            "eligibleRows": sum(unmapped.values()),
            "byType": dict(unmapped),
        },
        "tagMatches": {term: dict(counts) for term, counts in tag_matches.items()},
        "artists": [
            {
                "artist": artist,
                "movement": movements.get(artist),
                "publicDomainRows": by_artist[artist],
                "metadataEligibleRows": artist_eligible[artist],
            }
            for artist in sorted(by_artist, key=lambda name: (-by_artist[name], name))
        ],
    }

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(f"CSV rows: {row_count:,}")
    print(f"Public-domain rows: {public_domain_rows:,}")
    print(f"Rows for mapped artists: {mapped_artist_rows:,}")
    print(f"Metadata-eligible rows: {metadata_eligible_rows:,}")
    print("Target movement coverage:")
    for movement in sorted(target_movements):
        data = movement_report[movement]
        print(f"  {movement}: {data['eligibleRows']} rows {data['byType']}")
    print("Tag matches (any artist, public domain):")
    for term, counts in tag_matches.items():
        print(f"  {term}: {counts.get('rows', 0)}")
    print(f"Written to {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

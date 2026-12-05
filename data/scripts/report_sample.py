"""Generate a human-readable Markdown summary of a curated dataset."""

from __future__ import annotations

import argparse
import json
from collections import Counter
from pathlib import Path
from typing import Any

from met_schema import now_utc_iso

DEFAULT_ARTWORKS = Path("data/curated/artworks_sample.json")
DEFAULT_ARTISTS = Path("data/curated/artists_sample.json")
DEFAULT_REPORT = Path("data/reports/sample_validation_report.json")
DEFAULT_OUT = Path("data/reports/sample_summary.md")

TARGET_MOVEMENTS = ["cubism", "surrealism", "abstract_art", "contemporary_art"]


def count(records: list[dict[str, Any]], field: str) -> str:
    values: Counter[str] = Counter()
    for record in records:
        value = record.get(field)
        if isinstance(value, list):
            values.update(value or ["unknown"])
        else:
            values[value or "unknown"] += 1
    return ", ".join(f"{name}: {amount}" for name, amount in sorted(values.items()))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artworks", type=Path, default=DEFAULT_ARTWORKS)
    parser.add_argument("--artists", type=Path, default=DEFAULT_ARTISTS)
    parser.add_argument("--report", type=Path, default=DEFAULT_REPORT)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--title", default="Dataset Summary")
    parser.add_argument("--expected-count", type=int, default=None)
    args = parser.parse_args()

    artworks = json.loads(args.artworks.read_text(encoding="utf-8"))
    artists = json.loads(args.artists.read_text(encoding="utf-8"))
    report = json.loads(args.report.read_text(encoding="utf-8"))
    present_movements = set(report.get("acceptedByMovement", {}))
    missing_movements = [movement for movement in TARGET_MOVEMENTS if movement not in present_movements]

    lines = [
        f"# {args.title}",
        "",
        f"Generated: {now_utc_iso()}",
        "",
        "## Result",
        "",
        f"- Artworks: **{len(artworks)}**",
        f"- Artist documents: **{len(artists)}**",
        f"- Source: **{report.get('source', 'Met Open Access CSV + Object API')}**",
        f"- Public-domain records: **{sum(1 for a in artworks if a['isPublicDomain'])}/{len(artworks)}**",
        "- Firebase writes: **none** (dry run only)",
        "",
        "## Composition",
        "",
        f"- Types: {count(artworks, 'artworkType')}",
        f"- Movements: {count(artworks, 'artMovement')}",
        f"- Periods: {count(artworks, 'historicalPeriod')}",
        f"- Themes: {count(artworks, 'themes')}",
        "",
        "## Records",
        "",
        "| ID | Title | Artist | Type | Movement | Period |",
        "|---|---|---|---|---|---|",
    ]

    if args.expected_count is not None:
        lines.insert(7, f"- Expected count: **{args.expected_count}**")

    for artwork in artworks:
        title = artwork["title"].replace("|", "\\|")
        artist = artwork["artist"].replace("|", "\\|")
        lines.append(
            f"| `{artwork['artworkId']}` | {title} | {artist} | "
            f"{artwork['artworkType']} | {artwork['artMovement'] or '—'} | "
            f"{artwork['historicalPeriod'] or '—'} |"
        )

    lines.extend(
        [
            "",
            "## Validation",
            "",
            f"- Candidates evaluated: {report.get('candidatesEvaluated', 'unknown')}",
            f"- Validation failures: {report.get('rejectedCount', 'unknown')}",
            f"- Skipped for artist diversity: {report.get('skippedCount', 'unknown')}",
            f"- Image errors in independent check: {len(report.get('imageErrors', []))}",
            "",
            "The independent validator checked:",
            "",
            "1. CSV/JSON consistency",
            "2. unique artwork IDs and Met object IDs",
            "3. required fields and controlled vocabularies",
            "4. public-domain status and CC0 license",
            "5. Met HTTPS image URLs and image content types",
            "6. artist references",
            "7. dataset size and unique IDs",
            "",
            "## Missing or intentionally null data",
            "",
            f"- Descriptions: {report.get('missingOptionalFields', {}).get('description', 'unknown')} null",
            f"- Unmapped movements: {report.get('missingOptionalFields', {}).get('artMovement', 'unknown')}",
            "",
            "Descriptions are null because the Met API does not provide curatorial",
            "text for these records. No description was invented.",
            "",
            "## Coverage limitations",
            "",
        ]
    )

    if missing_movements:
        lines.append(
            "- Missing target movements: " + ", ".join(missing_movements) + "."
        )
        lines.append(
            "  Public-domain Met records for the reviewed artists were not"
        )
        lines.append(
            "  available with the required image, date, and theme metadata."
        )
    else:
        lines.append("- All target movements are represented.")

    lines.extend(
        [
            "- Photography and sculpture carry null movement because the controlled",
            "  movement vocabulary is painting-centric; an artist-level label would",
            "  overstate the metadata.",
            "- Color tags are deterministic visual heuristics, not curatorial facts.",
            "",
            "## Firebase readiness",
            "",
            f"- `{args.artworks.name}` and `{args.artists.name}` are the import payloads.",
            "- `seed_firestore.py` validates them and supports a dry run.",
            "- The Firebase Emulator Suite is not started and no Firestore writes were made.",
            "- The Android emulator is a separate tool and is not involved in this import.",
            "",
            "## Expansion",
            "",
            "To expand beyond this dataset, add reviewed artists to",
            "`data/curated/artist_movements.csv`, increase the candidate limit, run",
            "`build_sample.py` with explicit type targets, and re-run the validator.",
            "Do not relax the validation rules to reach the count.",
            "",
        ]
    )

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text("\n".join(lines), encoding="utf-8")
    print(f"Wrote {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

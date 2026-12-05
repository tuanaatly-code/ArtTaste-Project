"""Validate Met candidates and build the curated 15-20 artwork sample.

The script is independent of Firebase. It fetches object metadata and images,
validates them, derives color tags, and writes CSV/JSON artifacts plus a
machine-readable validation report.
"""

from __future__ import annotations

import argparse
import colorsys
import csv
import io
import json
import time
import urllib.error
import urllib.request
from collections import Counter, defaultdict
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from PIL import Image

from met_schema import (
    ARTWORK_TYPES,
    COLORS,
    MOVEMENTS,
    PERIODS,
    SOURCE_ARTIST_ROLES,
    SOURCE_MUSEUM,
    clean,
    load_artist_movements,
    make_artist_id,
    map_artwork_type,
    map_period_from_dates,
    map_themes,
    movement_date_is_compatible,
    now_utc_iso,
    parse_tags,
    validate_record,
)

DEFAULT_CANDIDATES = Path("data/raw/sample_candidates.json")
DEFAULT_IMAGE_CACHE = Path("data/raw/images")
DEFAULT_JSON_CACHE = Path("data/raw/met_objects")
DEFAULT_ARTWORKS_CSV = Path("data/curated/artworks_sample.csv")
DEFAULT_ARTWORKS_JSON = Path("data/curated/artworks_sample.json")
DEFAULT_ARTISTS_CSV = Path("data/curated/artists_sample.csv")
DEFAULT_ARTISTS_JSON = Path("data/curated/artists_sample.json")
DEFAULT_REPORT = Path("data/reports/sample_validation_report.json")

USER_AGENT = "ArtTasteDataset/0.1 (student project; contact: local developer)"
MAX_IMAGE_BYTES = 15 * 1024 * 1024
IMAGE_REQUEST_TIMEOUT = 45

DEFAULT_TARGETS = {
    "painting": 7,
    "photography": 3,
    "sculpture": 3,
    "printmaking": 4,
    "drawing": 3,
}

# The Met dataset contains two display-name variants for Rembrandt that share
# the same source constituent ID. Keep one canonical artist identity; preserve
# each artwork's museum display string.
ARTIST_CANONICAL_OVERRIDES = {
    "162297": {
        "artistId": "artist_rembrandt",
        "name": "Rembrandt",
        "biography": "Dutch, Leiden 1606–1669 Amsterdam",
    },
}


@dataclass
class ImageResult:
    data: bytes
    content_type: str
    url: str


def fetch_json(object_id: str, cache_dir: Path, *, refresh: bool = False) -> dict[str, Any]:
    cache_path = cache_dir / f"{object_id}.json"
    if cache_path.exists() and not refresh:
        return json.loads(cache_path.read_text(encoding="utf-8"))

    url = f"https://collectionapi.metmuseum.org/public/collection/v1/objects/{object_id}"
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=30) as response:
        payload = json.loads(response.read().decode("utf-8"))

    cache_dir.mkdir(parents=True, exist_ok=True)
    cache_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return payload


def fetch_image(url: str, cache_path: Path, *, refresh: bool = False) -> ImageResult:
    if cache_path.exists() and not refresh:
        data = cache_path.read_bytes()
        return ImageResult(data=data, content_type="image/cached", url=url)

    request = urllib.request.Request(
        url,
        headers={"User-Agent": USER_AGENT, "Accept": "image/*"},
    )
    with urllib.request.urlopen(request, timeout=IMAGE_REQUEST_TIMEOUT) as response:
        content_type = response.headers.get_content_type()
        if not content_type.startswith("image/"):
            raise ValueError(f"unexpected content type: {content_type}")
        data = response.read(MAX_IMAGE_BYTES + 1)
        if len(data) > MAX_IMAGE_BYTES:
            raise ValueError("image exceeds size limit")
        if not data:
            raise ValueError("empty image response")

    cache_path.parent.mkdir(parents=True, exist_ok=True)
    cache_path.write_bytes(data)
    return ImageResult(data=data, content_type=content_type, url=url)


def analyze_colors(image_bytes: bytes) -> list[str]:
    """Derive a small, documented color palette from the image.

    This is a visual heuristic, not a curatorial fact. It is deterministic for
    a given image and is recorded in the validation report.
    """
    image = Image.open(io.BytesIO(image_bytes)).convert("RGB")
    image.thumbnail((128, 128))

    pixels = list(image.getdata())
    if not pixels:
        return []

    total_v = 0.0
    total_s = 0.0
    warm = 0
    cool = 0
    neutral = 0

    for red, green, blue in pixels:
        hue, saturation, value = colorsys.rgb_to_hsv(red / 255, green / 255, blue / 255)
        total_v += value
        total_s += saturation
        if saturation < 0.15:
            neutral += 1
        if saturation > 0.20 and (hue < 60 / 360 or hue > 300 / 360):
            warm += 1
        elif saturation > 0.20 and 60 / 360 <= hue <= 300 / 360:
            cool += 1

    count = len(pixels)
    mean_v = total_v / count
    mean_s = total_s / count
    warm_ratio = warm / count
    cool_ratio = cool / count

    if mean_s < 0.18:
        tags = ["neutral"]
        if mean_v < 0.35:
            tags.insert(0, "dark")
        return tags[:2]

    tags: list[str] = []
    if mean_v < 0.35:
        tags.append("dark")
    elif mean_s < 0.35 and mean_v > 0.70:
        tags.append("pastel")

    if warm_ratio >= 0.20 and warm_ratio >= cool_ratio:
        tags.append("warm")
    elif cool_ratio >= 0.20 and cool_ratio > warm_ratio:
        tags.append("cool")

    if not tags:
        tags.append("neutral")

    order = ["warm", "cool", "pastel", "dark", "neutral"]
    return [tag for tag in order if tag in set(tags)][:2]


def record_from_candidate(
    candidate: dict[str, Any],
    obj: dict[str, Any],
    image: ImageResult,
    movements: dict[str, str | None],
) -> dict[str, Any]:
    object_id = str(obj.get("objectID") or candidate["sourceObjectId"])
    json_artist = clean(obj.get("artistDisplayName")) or candidate["artist"]
    movement = movements.get(json_artist, candidate.get("artMovement"))
    if movement is None and candidate.get("artMovement") is not None:
        movement = candidate["artMovement"]

    classification = clean(obj.get("classification")) or candidate.get("classification")
    object_name = clean(obj.get("objectName")) or candidate.get("objectName")
    medium = clean(obj.get("medium")) or candidate.get("medium")
    artwork_type = map_artwork_type(classification, object_name, medium)

    # The controlled movement vocabulary is painting-centric. An artist-level
    # mapping is not sufficient to label a photograph or sculpture as
    # Impressionist, Cubist, etc. Keep those movements null rather than
    # overstating the metadata.
    if artwork_type in {"photography", "sculpture", "digital_art"}:
        movement = None

    tags = set(candidate.get("tags") or [])
    for tag in obj.get("tags") or []:
        term = clean(tag.get("term")) if isinstance(tag, dict) else None
        if term:
            tags.add(term)
    themes = map_themes(sorted(tags))

    begin_date = obj.get("objectBeginDate")
    if begin_date in (None, "", 0):
        begin_date = candidate.get("objectBeginDate")
    end_date = obj.get("objectEndDate") or candidate.get("objectEndDate")
    object_date = clean(obj.get("objectDate")) or candidate.get("creationDate")
    period = map_period_from_dates(object_date, begin_date, end_date) or candidate.get(
        "historicalPeriod"
    )

    image_url = clean(obj.get("primaryImageSmall")) or clean(obj.get("primaryImage"))
    source_url = clean(obj.get("objectURL")) or candidate["sourceUrl"]
    artist = json_artist
    artist_id = make_artist_id(artist)

    constituents = [
        constituent
        for constituent in (obj.get("constituents") or [])
        if isinstance(constituent, dict)
    ]
    if not constituents:
        raise ValueError("object API has no artist constituent")
    if len(constituents) != 1:
        raise ValueError(
            f"expected exactly one artist constituent, found {len(constituents)}"
        )

    constituent = constituents[0]
    raw_artist_id = constituent.get("constituentID")
    if raw_artist_id is None or not str(raw_artist_id).isdigit():
        raise ValueError("object API constituent has no numeric constituentID")
    source_artist_id = str(raw_artist_id)
    source_artist_role = clean(constituent.get("role"))
    if source_artist_role not in SOURCE_ARTIST_ROLES:
        raise ValueError(
            f"unsupported source artist role: {source_artist_role!r}"
        )

    return {
        "artworkId": f"met_{object_id}",
        "title": clean(obj.get("title")) or candidate["title"],
        "artist": artist,
        "artistId": artist_id,
        "imageUrl": image_url,
        "description": None,
        "creationDate": clean(obj.get("objectDate")) or candidate.get("creationDate"),
        "artMovement": movement,
        "artworkType": artwork_type,
        "colors": analyze_colors(image.data),
        "themes": themes,
        "historicalPeriod": period,
        "sourceMuseum": SOURCE_MUSEUM,
        "sourceUrl": source_url,
        "isSponsored": False,
        "creditLine": clean(obj.get("creditLine")) or candidate.get("creditLine"),
        "license": "CC0",
        "isPublicDomain": obj.get("isPublicDomain") is True,
        "sourceObjectId": object_id,
        "sourceArtistId": source_artist_id,
        "sourceArtistRole": source_artist_role,
        "metadataSource": "Met Open Access CSV + Object API",
    }


def validate_candidate(
    candidate: dict[str, Any],
    *,
    cache_json: Path,
    cache_images: Path,
    movements: dict[str, str | None],
    refresh: bool,
) -> tuple[dict[str, Any] | None, str | None]:
    object_id = candidate["sourceObjectId"]
    try:
        obj = fetch_json(object_id, cache_json, refresh=refresh)
    except (urllib.error.URLError, TimeoutError, ValueError, json.JSONDecodeError) as exc:
        return None, f"metadata fetch failed: {exc}"

    if obj.get("isPublicDomain") is not True:
        return None, "object API does not confirm public domain"

    image_url = clean(obj.get("primaryImageSmall")) or clean(obj.get("primaryImage"))
    if not image_url:
        return None, "object has no image URL"
    if not image_url.startswith("https://images.metmuseum.org/"):
        return None, "image URL is not an approved Met HTTPS URL"

    image_cache_path = cache_images / f"{object_id}.jpg"
    try:
        image = fetch_image(image_url, image_cache_path, refresh=refresh)
    except (urllib.error.URLError, TimeoutError, ValueError, OSError) as exc:
        return None, f"image validation failed: {exc}"

    try:
        with Image.open(io.BytesIO(image.data)) as probe:
            probe.verify()
    except Exception as exc:  # Pillow raises several image-specific errors
        return None, f"image could not be decoded: {exc}"

    try:
        record = record_from_candidate(candidate, obj, image, movements)
    except ValueError as exc:
        return None, f"source artist validation failed: {exc}"
    if not movement_date_is_compatible(
        record["artMovement"],
        obj.get("objectBeginDate"),
        obj.get("objectDate"),
        obj.get("objectEndDate"),
    ):
        return None, "movement is incompatible with the object date"
    errors = validate_record(record, require_theme=True)
    if errors:
        return None, "record validation failed: " + "; ".join(errors)

    return record, None


def parse_targets(raw: str) -> dict[str, int]:
    targets: dict[str, int] = {}
    for part in raw.split(","):
        part = part.strip()
        if not part:
            continue
        if "=" not in part:
            raise ValueError(f"invalid target '{part}', expected type=count")
        artwork_type, count_text = part.split("=", 1)
        artwork_type = artwork_type.strip()
        if artwork_type not in ARTWORK_TYPES:
            raise ValueError(f"unknown artwork type '{artwork_type}'")
        targets[artwork_type] = int(count_text)
    if not targets:
        raise ValueError("target list is empty")
    return targets


def order_for_diversity(
    candidates: list[dict[str, Any]],
    max_per_artist: int,
) -> list[dict[str, Any]]:
    """Interleave artists across movements, preferring 3-5 works per artist.

    Candidates for one artist are kept together so the selector can reach the
    desired artist depth. Movements still take turns, preventing one movement
    from filling the whole type quota.
    """
    by_movement: dict[str, dict[str, list[dict[str, Any]]]] = defaultdict(
        lambda: defaultdict(list)
    )
    for candidate in candidates:
        movement = candidate.get("artMovement") or "unmapped"
        by_movement[movement][candidate["artist"]].append(candidate)

    queues: dict[str, list[tuple[str, list[dict[str, Any]]]]] = {}
    for movement, artists in by_movement.items():
        buckets = list(artists.items())
        buckets.sort(key=lambda item: (-len(item[1]), item[0]))
        queues[movement] = buckets

    ordered: list[dict[str, Any]] = []
    movements = sorted(queues)
    while any(queues[movement] for movement in movements):
        for movement in movements:
            if not queues[movement]:
                continue
            _artist, items = queues[movement].pop(0)
            ordered.extend(items[:max_per_artist])
    return ordered


def select_by_targets(
    candidates: list[dict[str, Any]],
    *,
    targets: dict[str, int],
    limit: int,
    minimum: int,
    max_per_artist: int,
    cache_json: Path,
    cache_images: Path,
    movements: dict[str, str | None],
    refresh: bool,
) -> tuple[list[dict[str, Any]], list[dict[str, str]], list[dict[str, str]], int]:
    by_type: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for candidate in candidates:
        by_type[candidate["artworkType"]].append(candidate)

    accepted: list[dict[str, Any]] = []
    rejections: list[dict[str, str]] = []
    skips: list[dict[str, str]] = []
    artist_counts: Counter[str] = Counter()
    evaluated = 0
    evaluated_ids: set[str] = set()

    for artwork_type, target in targets.items():
        type_records = 0
        for candidate in order_for_diversity(by_type.get(artwork_type, []), max_per_artist):
            if type_records >= target or len(accepted) >= limit:
                break
            if artist_counts[candidate["artist"]] >= max_per_artist:
                skips.append(
                    {
                        "artworkId": candidate["artworkId"],
                        "reason": "artist diversity limit",
                    }
                )
                continue

            evaluated += 1
            evaluated_ids.add(candidate["artworkId"])
            record, reason = validate_candidate(
                candidate,
                cache_json=cache_json,
                cache_images=cache_images,
                movements=movements,
                refresh=refresh,
            )
            if record is None:
                rejections.append(
                    {"artworkId": candidate["artworkId"], "reason": reason or "unknown"}
                )
                continue
            if record["artworkType"] != artwork_type:
                rejections.append(
                    {
                        "artworkId": candidate["artworkId"],
                        "reason": "validated type differs from selected type",
                    }
                )
                continue

            accepted.append(record)
            artist_counts[record["artist"]] += 1
            type_records += 1
            time.sleep(0.15)

    selected_ids = {record["artworkId"] for record in accepted}
    if len(accepted) < limit:
        for candidate in candidates:
            if len(accepted) >= limit:
                break
            if candidate["artworkId"] in selected_ids or candidate["artworkId"] in evaluated_ids:
                continue
            if artist_counts[candidate["artist"]] >= max_per_artist:
                continue
            evaluated += 1
            evaluated_ids.add(candidate["artworkId"])
            record, reason = validate_candidate(
                candidate,
                cache_json=cache_json,
                cache_images=cache_images,
                movements=movements,
                refresh=refresh,
            )
            if record is None:
                rejections.append(
                    {"artworkId": candidate["artworkId"], "reason": reason or "unknown"}
                )
                continue
            if record["artworkId"] in selected_ids:
                continue
            accepted.append(record)
            selected_ids.add(record["artworkId"])
            artist_counts[record["artist"]] += 1
            time.sleep(0.15)

    return accepted, rejections, skips, evaluated


def write_csv(path: Path, records: list[dict[str, Any]]) -> None:
    columns = [
        "artworkId",
        "title",
        "artist",
        "artistId",
        "imageUrl",
        "description",
        "creationDate",
        "artMovement",
        "artworkType",
        "colors",
        "themes",
        "historicalPeriod",
        "sourceMuseum",
        "sourceUrl",
        "isSponsored",
        "creditLine",
        "license",
        "isPublicDomain",
        "sourceObjectId",
        "sourceArtistId",
        "sourceArtistRole",
        "metadataSource",
    ]
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=columns)
        writer.writeheader()
        for record in records:
            row = dict(record)
            row["colors"] = "|".join(record["colors"])
            row["themes"] = "|".join(record["themes"])
            writer.writerow({column: row.get(column) for column in columns})


def build_artists(
    records: list[dict[str, Any]],
    candidates: dict[str, dict[str, Any]],
) -> list[dict[str, Any]]:
    groups: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for record in records:
        source_artist_id = record.get("sourceArtistId")
        if not source_artist_id:
            raise ValueError(
                f"{record.get('artworkId')}: sourceArtistId is required"
            )
        groups[str(source_artist_id)].append(record)

    artists: list[dict[str, Any]] = []
    for source_artist_id in sorted(
        groups,
        key=lambda value: (int(value) if value.isdigit() else 0, value),
    ):
        group = groups[source_artist_id]
        artist_ids = {record["artistId"] for record in group}
        override = ARTIST_CANONICAL_OVERRIDES.get(source_artist_id)

        if override:
            canonical_id = override["artistId"]
            canonical_name = override["name"]
            biography = override["biography"]
        else:
            if len(artist_ids) != 1:
                raise ValueError(
                    f"sourceArtistId {source_artist_id} has multiple artistIds "
                    f"{sorted(artist_ids)}; add a canonical artist override"
                )
            canonical_id = next(iter(artist_ids))
            first = group[0]
            canonical_name = first["artist"]
            source = candidates.get(first["artworkId"], {})
            biography = source.get("artistBio")

        for record in group:
            record["artistId"] = canonical_id

        artists.append(
            {
                "artistId": canonical_id,
                "name": canonical_name,
                "biography": biography,
                "imageUrl": None,
                "website": None,
                "artistType": "individual",
                "sourceArtistId": source_artist_id,
            }
        )

    return artists


def write_artists_csv(path: Path, artists: list[dict[str, Any]]) -> None:
    columns = [
        "artistId",
        "name",
        "biography",
        "imageUrl",
        "website",
        "artistType",
        "sourceArtistId",
    ]
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=columns)
        writer.writeheader()
        for artist in artists:
            writer.writerow({column: artist.get(column) for column in columns})


def build_report(
    *,
    evaluated: int,
    records: list[dict[str, Any]],
    rejections: list[dict[str, str]],
    skips: list[dict[str, str]],
    candidates: list[dict[str, Any]],
    target_types: dict[str, int],
    sample_target: int,
    max_per_artist: int,
) -> dict[str, Any]:
    missing = {
        field: sum(1 for record in records if record.get(field) in (None, ""))
        for field in ("description", "creationDate", "artMovement", "historicalPeriod", "creditLine")
    }
    return {
        "generatedAt": now_utc_iso(),
        "source": "Met Open Access CSV + Object API",
        "sampleTarget": sample_target,
        "targetTypes": target_types,
        "maxPerArtist": max_per_artist,
        "candidatesEvaluated": evaluated,
        "acceptedCount": len(records),
        "rejectedCount": len(rejections),
        "skippedCount": len(skips),
        "acceptedByMovement": dict(Counter(record["artMovement"] or "unmapped" for record in records)),
        "acceptedByType": dict(Counter(record["artworkType"] for record in records)),
        "acceptedByPeriod": dict(Counter(record["historicalPeriod"] or "unmapped" for record in records)),
        "acceptedByColor": dict(Counter(color for record in records for color in record["colors"])),
        "missingOptionalFields": missing,
        "rejections": rejections,
        "skips": skips,
        "records": [
            {
                "artworkId": record["artworkId"],
                "title": record["title"],
                "artist": record["artist"],
                "imageUrl": record["imageUrl"],
                "sourceUrl": record["sourceUrl"],
                "artMovement": record["artMovement"],
                "artworkType": record["artworkType"],
                "colors": record["colors"],
                "themes": record["themes"],
                "historicalPeriod": record["historicalPeriod"],
                "sourceArtistId": record["sourceArtistId"],
                "sourceArtistRole": record["sourceArtistRole"],
            }
            for record in records
        ],
        "candidateCount": len(candidates),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidates", type=Path, default=DEFAULT_CANDIDATES)
    parser.add_argument("--mapping", type=Path, default=Path("data/curated/artist_movements.csv"))
    parser.add_argument("--limit", type=int, default=20)
    parser.add_argument("--minimum", type=int, default=15)
    parser.add_argument("--max-per-artist", type=int, default=5)
    parser.add_argument(
        "--target",
        default="painting=7,photography=3,sculpture=3,printmaking=4,drawing=3",
        help="Comma-separated artwork type quotas for the sample.",
    )
    parser.add_argument("--refresh", action="store_true")
    parser.add_argument("--artworks-csv", type=Path, default=DEFAULT_ARTWORKS_CSV)
    parser.add_argument("--artworks-json", type=Path, default=DEFAULT_ARTWORKS_JSON)
    parser.add_argument("--artists-csv", type=Path, default=DEFAULT_ARTISTS_CSV)
    parser.add_argument("--artists-json", type=Path, default=DEFAULT_ARTISTS_JSON)
    parser.add_argument("--report", type=Path, default=DEFAULT_REPORT)
    args = parser.parse_args()

    payload = json.loads(args.candidates.read_text(encoding="utf-8"))
    candidates = payload["candidates"]
    movements = load_artist_movements(str(args.mapping))
    candidate_by_id = {candidate["artworkId"]: candidate for candidate in candidates}
    targets = parse_targets(args.target)

    accepted, rejections, skips, evaluated = select_by_targets(
        candidates,
        targets=targets,
        limit=args.limit,
        minimum=args.minimum,
        max_per_artist=args.max_per_artist,
        cache_json=DEFAULT_JSON_CACHE,
        cache_images=DEFAULT_IMAGE_CACHE,
        movements=movements,
        refresh=args.refresh,
    )

    if len(accepted) < args.minimum:
        print(f"Only {len(accepted)} records accepted; minimum is {args.minimum}.")
        print("Rejections:", json.dumps(rejections, indent=2, ensure_ascii=False))
        return 1

    artists = build_artists(accepted, candidate_by_id)
    write_csv(args.artworks_csv, accepted)
    args.artworks_json.parent.mkdir(parents=True, exist_ok=True)
    args.artworks_json.write_text(
        json.dumps(accepted, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )

    write_artists_csv(args.artists_csv, artists)
    args.artists_json.parent.mkdir(parents=True, exist_ok=True)
    args.artists_json.write_text(
        json.dumps(artists, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )

    report = build_report(
        evaluated=evaluated,
        records=accepted,
        rejections=rejections,
        skips=skips,
        candidates=candidates,
        target_types=targets,
        sample_target=args.limit,
        max_per_artist=args.max_per_artist,
    )
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(f"Accepted {len(accepted)} records; rejected {len(rejections)}; skipped {len(skips)}.")
    print("By movement:", report["acceptedByMovement"])
    print("By type:", report["acceptedByType"])
    print("By period:", report["acceptedByPeriod"])
    print(f"Artworks CSV: {args.artworks_csv}")
    print(f"Artworks JSON: {args.artworks_json}")
    print(f"Report: {args.report}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

"""Merge an R2 migration patch into the Commons canonical pilot catalog.

Inputs:
- a complete ``{artworks, artists}`` Commons catalog from the adapter;
- a JSON list of patch entries from migrate_images_to_r2.py.

The merge updates only image delivery/provenance fields, never artists or
unrelated artwork metadata. It never writes to the input files and does not
connect to Firestore or R2.
"""

from __future__ import annotations

import argparse
import copy
import json
import urllib.parse
from pathlib import Path
from typing import Any, Sequence

from met_schema import COMMONS_LICENSES

from import_catalog import build_plan

PATCH_FIELDS = (
    "imageUrl",
    "sourceImageUrl",
    "sourceType",
    "sourceUrl",
    "sourceFileId",
    "license",
    "licenseUrl",
    "attribution",
    "redistributionAllowed",
    "commercialUseAllowed",
    "shareAlike",
    "imageModified",
)
COMMONS_SOURCE_HOST = "upload.wikimedia.org"


class MergeError(RuntimeError):
    """Patch or catalog cannot be merged safely."""


def _required_string(item: dict[str, Any], field: str) -> str:
    value = item.get(field)
    if not isinstance(value, str) or not value.strip():
        raise MergeError(f"patch is missing required {field}")
    return value.strip()


def _validate_patch_entry(entry: dict[str, Any], artwork: dict[str, Any]) -> None:
    image_url = _required_string(entry, "imageUrl")
    parsed_image = urllib.parse.urlparse(image_url)
    if parsed_image.scheme != "https" or not parsed_image.netloc:
        raise MergeError("imageUrl must be an absolute HTTPS URL")

    source_image_url = _required_string(entry, "sourceImageUrl")
    parsed_source = urllib.parse.urlparse(source_image_url)
    if parsed_source.scheme != "https" or parsed_source.netloc != COMMONS_SOURCE_HOST:
        raise MergeError("sourceImageUrl must be an upload.wikimedia.org URL")
    if image_url == source_image_url:
        raise MergeError("imageUrl must not be the Commons source image URL")
    if parsed_image.netloc in {"upload.wikimedia.org", "commons.wikimedia.org"}:
        raise MergeError("imageUrl must be the verified R2 delivery URL")

    source_page = _required_string(entry, "sourceUrl")
    parsed_page = urllib.parse.urlparse(source_page)
    if (
        parsed_page.scheme != "https"
        or parsed_page.netloc != "commons.wikimedia.org"
        or not parsed_page.path.startswith("/wiki/File:")
    ):
        raise MergeError("sourceUrl must be a Commons File page")

    if entry.get("sourceType") != "wikimedia_commons":
        raise MergeError("sourceType must be wikimedia_commons")
    license_name = _required_string(entry, "license")
    expected_license_url = COMMONS_LICENSES.get(license_name)
    if expected_license_url is None:
        raise MergeError("unsupported Commons license")
    license_url = _required_string(entry, "licenseUrl")
    if license_url.rstrip("/") != expected_license_url.rstrip("/"):
        raise MergeError("licenseUrl does not match the license")

    for field in ("attribution", "sourceFileId"):
        _required_string(entry, field)
    for field in ("redistributionAllowed", "commercialUseAllowed"):
        if entry.get(field) is not True:
            raise MergeError(f"{field} must be true")
    share_alike = entry.get("shareAlike")
    if not isinstance(share_alike, bool) or share_alike != (license_name != "CC0"):
        raise MergeError("shareAlike does not match the license")
    if not isinstance(entry.get("imageModified"), bool):
        raise MergeError("imageModified must be a boolean")

    # Provenance must describe the same source as the catalog record.
    if artwork.get("sourceImageUrl") != source_image_url:
        raise MergeError("patch sourceImageUrl does not match the catalog record")
    if artwork.get("sourceUrl") != source_page:
        raise MergeError("patch sourceUrl does not match the catalog record")


def merge_catalog(
    catalog: dict[str, Any],
    patch: list[dict[str, Any]],
) -> dict[str, Any]:
    if not isinstance(catalog, dict):
        raise MergeError("catalog must be an object")
    artworks = catalog.get("artworks")
    artists = catalog.get("artists")
    if not isinstance(artworks, list) or not isinstance(artists, list):
        raise MergeError("catalog must contain artworks and artists lists")

    catalog_by_id: dict[str, dict[str, Any]] = {}
    for artwork in artworks:
        if not isinstance(artwork, dict):
            raise MergeError("catalog artwork must be an object")
        artwork_id = artwork.get("artworkId")
        if not isinstance(artwork_id, str) or not artwork_id:
            raise MergeError("catalog artwork has no artworkId")
        if artwork_id in catalog_by_id:
            raise MergeError(f"duplicate catalog artworkId: {artwork_id}")
        if artwork.get("sourceType") != "wikimedia_commons":
            raise MergeError("merge accepts only wikimedia_commons catalog records")
        catalog_by_id[artwork_id] = artwork

    if not isinstance(patch, list):
        raise MergeError("patch must be a JSON array")
    patch_by_id: dict[str, dict[str, Any]] = {}
    rejected: list[dict[str, str]] = []
    duplicate_ids: list[str] = []
    for entry in patch:
        if not isinstance(entry, dict):
            rejected.append({"artworkId": "<unknown>", "reason": "patch entry is not an object"})
            continue
        artwork_id = entry.get("artworkId")
        if not isinstance(artwork_id, str) or not artwork_id:
            rejected.append({"artworkId": "<unknown>", "reason": "missing artworkId"})
            continue
        if artwork_id in patch_by_id:
            duplicate_ids.append(artwork_id)
            rejected.append({"artworkId": artwork_id, "reason": "duplicate patch entry"})
            continue
        artwork = catalog_by_id.get(artwork_id)
        if artwork is None:
            rejected.append({"artworkId": artwork_id, "reason": "unknown artworkId"})
            continue
        try:
            _validate_patch_entry(entry, artwork)
        except MergeError as exc:
            rejected.append({"artworkId": artwork_id, "reason": str(exc)})
            continue
        patch_by_id[artwork_id] = entry

    if rejected:
        raise MergeError(
            "patch rejected; no merged catalog written: "
            + "; ".join(f"{item['artworkId']}: {item['reason']}" for item in rejected)
        )

    merged = copy.deepcopy(catalog)
    merged_by_id = {item["artworkId"]: item for item in merged["artworks"]}
    for artwork_id, entry in patch_by_id.items():
        target = merged_by_id[artwork_id]
        for field in PATCH_FIELDS:
            target[field] = entry[field]

    merged["artworks"].sort(key=lambda item: item["artworkId"])
    merged["artists"].sort(key=lambda item: item["artistId"])
    validation = build_plan(merged["artworks"], merged["artists"])
    if validation["errors"]:
        raise MergeError(
            "merged catalog failed importer validation: "
            + "; ".join(item["reason"] for item in validation["errors"])
        )
    merged["mergeSummary"] = {
        "matchedArtworks": len(patch_by_id),
        "updatedArtworks": len(patch_by_id),
        "catalogArtworks": len(artworks),
        "artworksWithoutPatch": len(artworks) - len(patch_by_id),
        "pendingDeliveryUrls": validation["summary"]["pendingDeliveryUrls"],
        "duplicatePatchIds": sorted(set(duplicate_ids)),
        "missingPatchIds": [],
        "rejected": [],
    }
    return merged


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--catalog", type=Path, required=True)
    parser.add_argument("--patch", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--report", type=Path, default=None)
    args = parser.parse_args(argv)

    try:
        catalog = json.loads(args.catalog.read_text(encoding="utf-8"))
        patch = json.loads(args.patch.read_text(encoding="utf-8"))
        if args.output.resolve() in {args.catalog.resolve(), args.patch.resolve()}:
            raise MergeError("output must not overwrite an input file")
        merged = merge_catalog(catalog, patch)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(
            json.dumps(merged, indent=2) + "\n",
            encoding="utf-8",
        )
        summary = merged["mergeSummary"]
        if args.report is not None:
            args.report.parent.mkdir(parents=True, exist_ok=True)
            args.report.write_text(
                json.dumps(summary, indent=2) + "\n",
                encoding="utf-8",
            )
        print(json.dumps(summary, sort_keys=True))
        return 0
    except (MergeError, OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"MERGE FAILED: {exc}")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

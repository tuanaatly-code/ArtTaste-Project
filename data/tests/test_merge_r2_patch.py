from __future__ import annotations

import copy
import json
import sys
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = REPO_ROOT / "data" / "scripts"
sys.path.insert(0, str(SCRIPTS))

import build_commons_canonical_pilot as adapter  # noqa: E402
import import_catalog  # noqa: E402
import merge_r2_patch as merger  # noqa: E402


def commons_catalog() -> dict:
    manifest = json.loads(
        (REPO_ROOT / "data" / "pilots" / "commons_contemporary_pilot.json").read_text(
            encoding="utf-8"
        )
    )
    return adapter.build_pilot(manifest)


def patch_entry(artwork: dict) -> dict:
    return {
        "artworkId": artwork["artworkId"],
        "imageUrl": f"https://images.example.r2.dev/artworks/{artwork['artworkId']}.jpg",
        "sourceImageUrl": artwork["sourceImageUrl"],
        "sourceType": "wikimedia_commons",
        "sourceUrl": artwork["sourceUrl"],
        "sourceFileId": artwork["sourceFileId"],
        "license": artwork["license"],
        "licenseUrl": artwork["licenseUrl"],
        "attribution": artwork["attribution"],
        "redistributionAllowed": True,
        "commercialUseAllowed": True,
        "shareAlike": artwork["shareAlike"],
        "imageModified": False,
    }


class MergePatchTests(unittest.TestCase):
    def setUp(self) -> None:
        self.catalog = commons_catalog()

    def test_successful_patch_merge_preserves_artists_and_fields(self) -> None:
        artwork = self.catalog["artworks"][0]
        original_artists = copy.deepcopy(self.catalog["artists"])
        original_title = artwork["title"]
        patch = [patch_entry(artwork)]

        merged = merger.merge_catalog(self.catalog, patch)
        merged_artwork = next(
            item for item in merged["artworks"] if item["artworkId"] == artwork["artworkId"]
        )

        self.assertEqual(merged_artwork["imageUrl"], patch[0]["imageUrl"])
        self.assertEqual(merged_artwork["title"], original_title)
        self.assertEqual(merged["artists"], original_artists)
        self.assertEqual(merged["mergeSummary"]["updatedArtworks"], 1)
        self.assertEqual(merged["mergeSummary"]["pendingDeliveryUrls"], 11)

    def test_import_catalog_accepts_fully_patched_catalog(self) -> None:
        patch = [patch_entry(artwork) for artwork in self.catalog["artworks"]]
        merged = merger.merge_catalog(self.catalog, patch)

        plan = import_catalog.build_plan(
            merged["artworks"],
            merged["artists"],
            require_delivery_image=True,
        )
        self.assertEqual(plan["errors"], [])
        self.assertEqual(plan["summary"]["invalid"], 0)
        self.assertEqual(plan["summary"]["pendingDeliveryUrls"], 0)

    def test_unknown_artwork_id_is_rejected(self) -> None:
        patch = [patch_entry(self.catalog["artworks"][0])]
        patch[0]["artworkId"] = "commons_unknown"

        with self.assertRaises(merger.MergeError):
            merger.merge_catalog(self.catalog, patch)

    def test_duplicate_patch_entry_is_rejected(self) -> None:
        patch = [patch_entry(self.catalog["artworks"][0])] * 2

        with self.assertRaises(merger.MergeError):
            merger.merge_catalog(self.catalog, patch)

    def test_missing_image_url_is_rejected(self) -> None:
        patch = [patch_entry(self.catalog["artworks"][0])]
        patch[0].pop("imageUrl")

        with self.assertRaises(merger.MergeError):
            merger.merge_catalog(self.catalog, patch)

    def test_commons_url_as_delivery_is_rejected(self) -> None:
        patch = [patch_entry(self.catalog["artworks"][0])]
        patch[0]["imageUrl"] = patch[0]["sourceImageUrl"]

        with self.assertRaises(merger.MergeError):
            merger.merge_catalog(self.catalog, patch)

    def test_incomplete_license_or_attribution_is_rejected(self) -> None:
        for field in ("license", "licenseUrl", "attribution"):
            with self.subTest(field=field):
                patch = [patch_entry(self.catalog["artworks"][0])]
                patch[0].pop(field)
                with self.assertRaises(merger.MergeError):
                    merger.merge_catalog(self.catalog, patch)

    def test_source_mismatch_is_rejected(self) -> None:
        patch = [patch_entry(self.catalog["artworks"][0])]
        patch[0]["sourceUrl"] = "https://commons.wikimedia.org/wiki/File:Different.jpg"

        with self.assertRaises(merger.MergeError):
            merger.merge_catalog(self.catalog, patch)

    def test_merge_is_deterministic(self) -> None:
        patch = [patch_entry(self.catalog["artworks"][0])]
        first = merger.merge_catalog(self.catalog, patch)
        second = merger.merge_catalog(self.catalog, patch)

        self.assertEqual(first, second)

    def test_inputs_are_not_modified(self) -> None:
        before_catalog = copy.deepcopy(self.catalog)
        patch = [patch_entry(self.catalog["artworks"][0])]
        before_patch = copy.deepcopy(patch)

        merger.merge_catalog(self.catalog, patch)

        self.assertEqual(self.catalog, before_catalog)
        self.assertEqual(patch, before_patch)


if __name__ == "__main__":
    unittest.main()

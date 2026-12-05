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

MANIFEST_PATH = REPO_ROOT / "data" / "pilots" / "commons_contemporary_pilot.json"


def manifest() -> dict:
    return json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))


class CommonsAdapterTests(unittest.TestCase):
    def test_manifest_produces_expected_eligible_subset(self) -> None:
        report = adapter.build_pilot(manifest())

        self.assertEqual(report["summary"]["manifestRecords"], 15)
        self.assertEqual(report["summary"]["eligibleArtworks"], 12)
        self.assertEqual(report["summary"]["eligibleArtists"], 4)
        self.assertEqual(report["summary"]["excluded"], 3)
        self.assertEqual(report["summary"]["invalid"], 0)
        self.assertEqual(
            {item["artworkId"] for item in report["excluded"]},
            {
                "commons_slava_ostap_berlin_starry_night",
                "commons_slava_ostap_the_hande",
                "commons_marie_hanlon_black_book",
            },
        )

    def test_dry_run_is_deterministic(self) -> None:
        first = adapter.build_pilot(manifest())
        second = adapter.build_pilot(manifest())

        self.assertEqual(first, second)
        self.assertEqual(
            [item["artworkId"] for item in first["artworks"]],
            [item["artworkId"] for item in second["artworks"]],
        )

    def test_missing_ids_generate_deterministic_identifiers(self) -> None:
        candidate = copy.deepcopy(manifest()["candidates"][0])
        candidate.pop("artworkId")
        candidate.pop("artistId")

        artwork_one, artist_one = adapter.convert_candidate(candidate)
        artwork_two, artist_two = adapter.convert_candidate(candidate)

        self.assertTrue(artwork_one["artworkId"].startswith("commons_"))
        self.assertTrue(artist_one["artistId"].startswith("artist_"))
        self.assertEqual(artwork_one, artwork_two)
        self.assertEqual(artist_one, artist_two)

    def test_missing_colors_themes_and_movement_are_preserved_as_sparse(self) -> None:
        report = adapter.build_pilot(manifest())

        for artwork in report["artworks"]:
            self.assertEqual(artwork["colors"], [])
            self.assertEqual(artwork["themes"], [])
            self.assertIsNone(artwork["artMovement"])
            self.assertIsNone(artwork["imageUrl"])
            self.assertEqual(artwork["sourceType"], "wikimedia_commons")

    def test_provenance_and_license_are_preserved(self) -> None:
        report = adapter.build_pilot(manifest())
        artwork = report["artworks"][0]

        self.assertIn("CC BY-SA", artwork["license"])
        self.assertEqual(
            artwork["licenseUrl"],
            "https://creativecommons.org/licenses/by-sa/3.0/"
            if artwork["license"] == "CC BY-SA 3.0"
            else "https://creativecommons.org/licenses/by-sa/4.0/",
        )
        self.assertTrue(artwork["attribution"])
        self.assertTrue(artwork["sourceFileId"])
        self.assertTrue(artwork["sourceUrl"].startswith("https://commons.wikimedia.org/wiki/File:"))
        self.assertTrue(artwork["sourceImageUrl"].startswith("https://upload.wikimedia.org/"))
        self.assertTrue(artwork["shareAlike"])
        self.assertFalse(artwork["imageModified"])

    def test_missing_license_is_invalid(self) -> None:
        data = manifest()
        data["candidates"][0].pop("license")

        report = adapter.build_pilot(data)

        self.assertEqual(report["summary"]["invalid"], 1)
        self.assertEqual(report["summary"]["eligibleArtworks"], 11)

    def test_unsupported_license_is_invalid(self) -> None:
        data = manifest()
        data["candidates"][0]["license"] = "CC BY-NC 4.0"
        data["candidates"][0]["licenseUrl"] = "https://creativecommons.org/licenses/by-nc/4.0/"

        report = adapter.build_pilot(data)

        self.assertEqual(report["summary"]["invalid"], 1)

    def test_duplicate_artwork_id_is_reported(self) -> None:
        data = manifest()
        data["candidates"].append(copy.deepcopy(data["candidates"][0]))

        report = adapter.build_pilot(data)

        self.assertEqual(report["summary"]["duplicateArtworkIds"], 1)
        self.assertEqual(report["summary"]["eligibleArtworks"], 12)

    def test_artist_records_do_not_invent_source_authority_ids(self) -> None:
        report = adapter.build_pilot(manifest())

        for artist in report["artists"]:
            self.assertEqual(artist["artistType"], "unknown")
            self.assertIsNone(artist["sourceArtistId"])
            self.assertEqual(artist["schemaVersion"], 1)


if __name__ == "__main__":
    unittest.main()

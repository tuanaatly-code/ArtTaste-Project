from __future__ import annotations

import copy
import json
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = REPO_ROOT / "data" / "scripts"
sys.path.insert(0, str(SCRIPTS))

import build_commons_canonical_pilot as adapter  # noqa: E402
import import_catalog as importer  # noqa: E402

MANIFEST_PATH = REPO_ROOT / "data" / "pilots" / "commons_contemporary_pilot.json"


def commons_catalog() -> tuple[list[dict], list[dict]]:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    report = adapter.build_pilot(manifest)
    return report["artworks"], report["artists"]


class FakeDocument:
    def __init__(self, document_id: str) -> None:
        self.id = document_id


class FakeCollection:
    def __init__(self, ids: set[str]) -> None:
        self.ids = ids

    def get(self):
        return [FakeDocument(document_id) for document_id in self.ids]

    def document(self, document_id: str):
        return SimpleNamespace(id=document_id)


class FakeBatch:
    def __init__(self, db: "FakeDb") -> None:
        self.db = db
        self.operations: list[tuple[str, str, dict]] = []

    def set(self, reference, data: dict) -> None:
        self.operations.append((reference.id, data))
        self.db.write_order.append(reference.id)

    def commit(self) -> None:
        self.db.committed = True


class FakeDb:
    def __init__(self, artists: set[str], artworks: set[str]) -> None:
        self.artists = artists
        self.artworks = artworks
        self.write_order: list[str] = []
        self.committed = False

    def collection(self, name: str) -> FakeCollection:
        if name == "artists":
            return FakeCollection(self.artists)
        if name == "artworks":
            return FakeCollection(self.artworks)
        raise AssertionError(name)

    def batch(self) -> FakeBatch:
        return FakeBatch(self)


class ImportPlanTests(unittest.TestCase):
    def test_commons_dry_run_reports_pending_delivery_urls(self) -> None:
        artworks, artists = commons_catalog()
        plan = importer.build_plan(artworks, artists)

        self.assertEqual(plan["summary"]["artists"], 4)
        self.assertEqual(plan["summary"]["artworks"], 12)
        self.assertEqual(plan["summary"]["pendingDeliveryUrls"], 12)
        self.assertEqual(plan["summary"]["invalid"], 0)
        self.assertFalse(plan["existingKnown"])

    def test_dry_run_is_repeatable(self) -> None:
        artworks, artists = commons_catalog()
        first = importer.build_plan(artworks, artists)
        second = importer.build_plan(artworks, artists)
        self.assertEqual(first, second)

    def test_duplicate_artwork_rejected(self) -> None:
        artworks, artists = commons_catalog()
        duplicate = copy.deepcopy(artworks[0])
        plan = importer.build_plan(artworks + [duplicate], artists)

        self.assertGreater(plan["summary"]["invalid"], 0)
        self.assertTrue(any("duplicate artwork" in item["reason"] for item in plan["errors"]))

    def test_broken_artist_reference_rejected(self) -> None:
        artworks, artists = commons_catalog()
        broken = copy.deepcopy(artworks[0])
        broken["artistId"] = "artist_missing"
        plan = importer.build_plan([broken], artists)

        self.assertTrue(any("broken artist" in item["reason"] for item in plan["errors"]))

    def test_missing_license_rejected(self) -> None:
        artworks, artists = commons_catalog()
        bad = copy.deepcopy(artworks[0])
        bad.pop("license")
        plan = importer.build_plan([bad], artists)

        self.assertTrue(any("license" in item["reason"] for item in plan["errors"]))

    def test_null_delivery_url_is_allowed_for_dry_run_but_rejected_for_apply(self) -> None:
        artworks, artists = commons_catalog()
        dry_run = importer.build_plan(artworks[:1], artists)
        self.assertEqual(dry_run["summary"]["invalid"], 0)
        self.assertEqual(dry_run["summary"]["pendingDeliveryUrls"], 1)

        apply_plan = importer.build_plan(
            artworks[:1],
            artists,
            require_delivery_image=True,
        )
        self.assertGreater(apply_plan["summary"]["invalid"], 0)
        self.assertTrue(
            any("R2 migration" in item["reason"] for item in apply_plan["errors"])
        )

    def test_apply_rejects_commons_original_as_delivery_url(self) -> None:
        artworks, artists = commons_catalog()
        artwork = copy.deepcopy(artworks[0])
        artwork["imageUrl"] = artwork["sourceImageUrl"]
        errors = importer.validate_delivery_image(artwork)
        self.assertTrue(errors)

    def test_r2_delivery_url_is_accepted(self) -> None:
        artworks, _ = commons_catalog()
        artwork = copy.deepcopy(artworks[0])
        artwork["imageUrl"] = "https://images.example.r2.dev/artworks/example.jpg"
        self.assertEqual(importer.validate_delivery_image(artwork), [])

    def test_existing_documents_are_not_marked_new(self) -> None:
        artworks, artists = commons_catalog()
        plan = importer.build_plan(
            artworks,
            artists,
            existing_artist_ids={artists[0]["artistId"]},
            existing_artwork_ids={artworks[0]["artworkId"]},
            existing_known=True,
        )

        self.assertEqual(plan["summary"]["existingArtists"], 1)
        self.assertEqual(plan["summary"]["existingArtworks"], 1)
        self.assertEqual(plan["summary"]["newArtists"], 3)
        self.assertEqual(plan["summary"]["newArtworks"], 11)

    def test_legacy_met_records_remain_valid(self) -> None:
        met_artworks = json.loads(
            (REPO_ROOT / "data" / "curated" / "artworks.json").read_text(
                encoding="utf-8"
            )
        )
        met_artists = json.loads(
            (REPO_ROOT / "data" / "curated" / "artists.json").read_text(
                encoding="utf-8"
            )
        )
        plan = importer.build_plan(met_artworks, met_artists)

        self.assertEqual(plan["summary"]["artworks"], 120)
        self.assertEqual(plan["summary"]["artists"], 29)
        self.assertEqual(plan["summary"]["invalid"], 0)

    def test_apply_writes_artists_before_artworks_and_skips_existing(self) -> None:
        artworks, artists = commons_catalog()
        for artwork in artworks:
            artwork["imageUrl"] = (
                f"https://images.example.r2.dev/artworks/{artwork['artworkId']}.jpg"
            )
        db = FakeDb(
            artists={artists[0]["artistId"]},
            artworks={artworks[0]["artworkId"]},
        )

        plan = importer.apply_plan(db, artworks, artists)

        self.assertEqual(plan["errors"], [])
        self.assertTrue(db.committed)
        self.assertEqual(db.write_order[0], artists[1]["artistId"])
        self.assertNotIn(artists[0]["artistId"], db.write_order)
        self.assertNotIn(artworks[0]["artworkId"], db.write_order)
        self.assertEqual(len(db.write_order), 3 + 11)


if __name__ == "__main__":
    unittest.main()

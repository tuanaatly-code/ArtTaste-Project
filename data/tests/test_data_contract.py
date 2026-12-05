from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = REPO_ROOT / "data" / "scripts"
sys.path.insert(0, str(SCRIPTS))

from met_schema import (  # noqa: E402
    COLORS,
    MOVEMENTS,
    PERIODS,
    THEMES,
    map_artwork_type,
    map_historical_period,
    map_period_from_dates,
    map_themes,
    movement_date_is_compatible,
    parse_object_year,
    slugify,
    validate_record,
)
from validate_dataset import compare_csv_json, load_csv, load_json  # noqa: E402


def valid_record() -> dict:
    return {
        "artworkId": "met_1",
        "title": "Example",
        "artist": "Claude Monet",
        "artistId": "artist_claude_monet",
        "imageUrl": "https://images.metmuseum.org/CRDImages/ep/original/test.jpg",
        "description": None,
        "creationDate": "1875",
        "artMovement": "impressionism",
        "artworkType": "painting",
        "colors": ["warm"],
        "themes": ["nature"],
        "historicalPeriod": "19th_century",
        "sourceMuseum": "The Metropolitan Museum of Art",
        "sourceUrl": "https://www.metmuseum.org/art/collection/search/1",
        "isSponsored": False,
        "creditLine": "Gift",
        "license": "CC0",
        "isPublicDomain": True,
        "sourceObjectId": "1",
        "sourceArtistId": "123",
        "sourceArtistRole": "Artist",
        "metadataSource": "test",
    }


class SchemaTests(unittest.TestCase):
    def test_commons_record_validates_with_provenance(self) -> None:
        record = valid_record()
        record.update(
            {
                "artworkId": "commons_example",
                "sourceType": "wikimedia_commons",
                "sourceUrl": "https://commons.wikimedia.org/wiki/File:Example.jpg",
                "sourceImageUrl": (
                    "https://upload.wikimedia.org/wikipedia/commons/example.jpg"
                ),
                "sourceFileId": "File:Example.jpg",
                "license": "CC BY-SA 4.0",
                "licenseUrl": "https://creativecommons.org/licenses/by-sa/4.0/",
                "attribution": "Example Artist, via Wikimedia Commons",
                "sourceMuseum": "Wikimedia Commons",
                "isPublicDomain": False,
                "redistributionAllowed": True,
                "commercialUseAllowed": True,
                "shareAlike": True,
                "imageModified": False,
            }
        )
        record.pop("sourceObjectId", None)
        record.pop("sourceArtistId", None)
        record.pop("sourceArtistRole", None)

        self.assertEqual(validate_record(record), [])

    def test_commons_record_rejects_unsupported_license(self) -> None:
        record = valid_record()
        record.update(
            {
                "artworkId": "commons_example",
                "sourceType": "wikimedia_commons",
                "sourceUrl": "https://commons.wikimedia.org/wiki/File:Example.jpg",
                "sourceImageUrl": (
                    "https://upload.wikimedia.org/wikipedia/commons/example.jpg"
                ),
                "sourceFileId": "File:Example.jpg",
                "license": "CC BY-NC 4.0",
                "licenseUrl": "https://creativecommons.org/licenses/by-nc/4.0/",
                "attribution": "Example Artist",
                "sourceMuseum": "Wikimedia Commons",
                "isPublicDomain": False,
                "redistributionAllowed": True,
                "commercialUseAllowed": True,
                "shareAlike": False,
                "imageModified": False,
            }
        )
        self.assertTrue(validate_record(record))

    def test_r2_delivery_url_requires_source_image_provenance(self) -> None:
        record = valid_record()
        record["imageUrl"] = "https://images.example.r2.dev/artworks/met_1.jpg"

        errors = validate_record(record)
        self.assertTrue(any("sourceImageUrl" in error for error in errors))

        record["sourceImageUrl"] = (
            "https://images.metmuseum.org/CRDImages/ep/original/test.jpg"
        )
        self.assertEqual(validate_record(record), [])

    def test_legacy_met_image_url_does_not_require_source_image_url(self) -> None:
        self.assertEqual(validate_record(valid_record()), [])

    def test_source_image_url_must_be_a_met_https_image(self) -> None:
        record = valid_record()
        record["sourceImageUrl"] = "http://images.metmuseum.org/example.jpg"
        errors = validate_record(record)
        self.assertTrue(any("sourceImageUrl" in error for error in errors))

    def test_slugify_makes_stable_artist_id(self) -> None:
        self.assertEqual(slugify("Vincent van Gogh"), "vincent_van_gogh")
        self.assertEqual(slugify("Édouard Manet"), "edouard_manet")

    def test_artwork_type_mapping(self) -> None:
        self.assertEqual(map_artwork_type("Paintings", "Painting", "Oil on canvas"), "painting")
        self.assertEqual(map_artwork_type("Photographs", "Photograph", "Albumen print"), "photography")
        self.assertEqual(map_artwork_type("Sculpture", "Sculpture", "Marble"), "sculpture")
        self.assertEqual(map_artwork_type("Drawings and Prints", "Print", "Etching"), "printmaking")
        self.assertEqual(map_artwork_type("Drawings and Prints", "Drawing", "Chalk"), "drawing")
        self.assertIsNone(map_artwork_type("Books", "Book", "Ink on paper"))

    def test_period_mapping(self) -> None:
        self.assertEqual(map_historical_period("1450"), "renaissance")
        self.assertEqual(map_historical_period("1650"), "baroque")
        self.assertEqual(map_historical_period("1889"), "19th_century")
        self.assertEqual(map_historical_period("1920"), "modern")
        self.assertEqual(map_historical_period("1980"), "contemporary")
        self.assertIsNone(map_historical_period("0"))
        self.assertIsNone(map_historical_period(""))

    def test_object_date_takes_precedence_over_artist_lifespan(self) -> None:
        # Poussin's object API returns 1594/1665 as the artist's lifespan, but
        # the drawing itself is dated ca. 1635–36. It must be Baroque.
        self.assertEqual(parse_object_year("ca. 1635–36", "1594", "1665"), 1635)
        self.assertEqual(map_period_from_dates("ca. 1635–36", "1594", "1665"), "baroque")

    def test_movement_date_compatibility_rejects_anachronism(self) -> None:
        self.assertTrue(movement_date_is_compatible("baroque", "1594", "ca. 1635–36", "1665"))
        self.assertFalse(movement_date_is_compatible("renaissance", "1800", "19th century", "1899"))

    def test_movement_and_period_must_be_consistent(self) -> None:
        record = valid_record()
        record["artMovement"] = "baroque"
        record["historicalPeriod"] = "renaissance"
        self.assertIn(
            "historicalPeriod is inconsistent with artMovement",
            validate_record(record),
        )

    def test_theme_mapping_uses_explicit_tags(self) -> None:
        self.assertEqual(
            set(map_themes(["Landscapes", "Trees", "Portraits"])),
            {"nature", "landscape", "portrait"},
        )
        self.assertEqual(map_themes(["Coins"]), [])

    def test_valid_record_passes(self) -> None:
        self.assertEqual(validate_record(valid_record()), [])

    def test_missing_required_field_fails(self) -> None:
        record = valid_record()
        record["title"] = ""
        self.assertIn("title is required", validate_record(record))

    def test_non_public_domain_fails(self) -> None:
        record = valid_record()
        record["isPublicDomain"] = False
        self.assertIn("isPublicDomain must be true", validate_record(record))

    def test_non_met_image_host_requires_source_provenance(self) -> None:
        record = valid_record()
        record["imageUrl"] = "https://example.com/image.jpg"
        errors = validate_record(record)
        self.assertTrue(any("sourceImageUrl" in error for error in errors))

    def test_unknown_enum_fails(self) -> None:
        record = valid_record()
        record["artMovement"] = "mannerism"
        self.assertIn("artMovement must be a controlled value", validate_record(record))

    def test_unknown_color_fails(self) -> None:
        record = valid_record()
        record["colors"] = ["orange"]
        self.assertIn("colors contains an unknown value", validate_record(record))

    def test_empty_theme_fails_for_sample(self) -> None:
        record = valid_record()
        record["themes"] = []
        self.assertIn("themes must not be empty for the validated sample", validate_record(record))


class SampleArtifactTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.csv_path = REPO_ROOT / "data" / "curated" / "artworks_sample.csv"
        cls.json_path = REPO_ROOT / "data" / "curated" / "artworks_sample.json"
        cls.artists_path = REPO_ROOT / "data" / "curated" / "artists_sample.json"

    def test_sample_artifacts_exist(self) -> None:
        self.assertTrue(self.csv_path.exists())
        self.assertTrue(self.json_path.exists())
        self.assertTrue(self.artists_path.exists())

    def test_sample_has_15_to_20_artworks(self) -> None:
        records = load_json(self.json_path)
        self.assertGreaterEqual(len(records), 15)
        self.assertLessEqual(len(records), 20)

    def test_sample_ids_are_unique(self) -> None:
        records = load_json(self.json_path)
        ids = [record["artworkId"] for record in records]
        self.assertEqual(len(ids), len(set(ids)))
        source_ids = [record["sourceObjectId"] for record in records]
        self.assertEqual(len(source_ids), len(set(source_ids)))

    def test_sample_preserves_source_ids(self) -> None:
        for record in load_json(self.json_path):
            self.assertEqual(record["artworkId"], f"met_{record['sourceObjectId']}")
            self.assertIn(record["sourceObjectId"], record["sourceUrl"])

    def test_sample_uses_controlled_vocabularies(self) -> None:
        for record in load_json(self.json_path):
            self.assertIn(record["artworkType"], {"painting", "photography", "sculpture", "digital_art", "drawing", "printmaking"})
            self.assertTrue(record["artMovement"] is None or record["artMovement"] in MOVEMENTS)
            self.assertTrue(record["historicalPeriod"] is None or record["historicalPeriod"] in PERIODS)
            self.assertTrue(set(record["colors"]).issubset(COLORS))
            self.assertTrue(set(record["themes"]).issubset(THEMES))

    def test_sample_is_public_domain_and_attributed(self) -> None:
        for record in load_json(self.json_path):
            self.assertTrue(record["isPublicDomain"])
            self.assertEqual(record["license"], "CC0")
            self.assertEqual(record["sourceMuseum"], "The Metropolitan Museum of Art")
            self.assertTrue(record["sourceUrl"].startswith("https://www.metmuseum.org/"))
            self.assertTrue(record["imageUrl"].startswith("https://images.metmuseum.org/"))

    def test_sample_has_artist_records(self) -> None:
        artists = load_json(self.artists_path)
        artist_ids = {artist["artistId"] for artist in artists}
        for record in load_json(self.json_path):
            self.assertIn(record["artistId"], artist_ids)

    def test_csv_and_json_are_consistent(self) -> None:
        csv_records = load_csv(self.csv_path)
        json_records = load_json(self.json_path)
        self.assertEqual(compare_csv_json(csv_records, json_records), [])

    def test_sample_records_validate(self) -> None:
        for record in load_json(self.json_path):
            self.assertEqual(validate_record(record), [], record["artworkId"])


class FinalDatasetTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.artworks_path = REPO_ROOT / "data" / "curated" / "artworks.json"
        cls.artists_path = REPO_ROOT / "data" / "curated" / "artists.json"
        cls.csv_path = REPO_ROOT / "data" / "curated" / "artworks.csv"
        cls.contract_report_path = (
            REPO_ROOT / "data" / "reports" / "dataset_contract_validation.json"
        )
        cls.artworks = load_json(cls.artworks_path)
        cls.artists = load_json(cls.artists_path)

    def test_has_120_artworks_and_29_artists(self) -> None:
        self.assertEqual(len(self.artworks), 120)
        self.assertEqual(len(self.artists), 29)

    def test_artist_work_distribution(self) -> None:
        by_id = {}
        for artwork in self.artworks:
            by_id[artwork["artistId"]] = by_id.get(artwork["artistId"], 0) + 1
        counts = [by_id.get(artist["artistId"], 0) for artist in self.artists]
        self.assertEqual(len(counts), 29)
        self.assertEqual(by_id["artist_rembrandt"], 10)
        self.assertGreaterEqual(sum(1 for count in counts if 3 <= count <= 5), 23)
        self.assertLessEqual(max(counts), 10)
        self.assertGreaterEqual(min(counts), 1)

    def test_type_distribution(self) -> None:
        counts = {}
        for artwork in self.artworks:
            counts[artwork["artworkType"]] = counts.get(artwork["artworkType"], 0) + 1
        self.assertEqual(counts["painting"], 45)
        self.assertEqual(counts["photography"], 20)
        self.assertEqual(counts["sculpture"], 15)
        self.assertEqual(counts["printmaking"], 20)
        self.assertEqual(counts["drawing"], 20)

    def test_all_records_validate(self) -> None:
        for artwork in self.artworks:
            self.assertEqual(validate_record(artwork), [], artwork["artworkId"])

    def test_csv_and_json_are_consistent(self) -> None:
        self.assertEqual(
            compare_csv_json(load_csv(self.csv_path), self.artworks),
            [],
        )

    def test_ids_and_source_ids_are_unique(self) -> None:
        ids = [artwork["artworkId"] for artwork in self.artworks]
        source_ids = [artwork["sourceObjectId"] for artwork in self.artworks]
        self.assertEqual(len(ids), len(set(ids)))
        self.assertEqual(len(source_ids), len(set(source_ids)))

    def test_artist_references_exist(self) -> None:
        artist_ids = {artist["artistId"] for artist in self.artists}
        for artwork in self.artworks:
            self.assertIn(artwork["artistId"], artist_ids)

    def test_artist_source_ids_are_unique(self) -> None:
        source_ids = [artist["sourceArtistId"] for artist in self.artists]
        self.assertEqual(len(source_ids), len(set(source_ids)))

    def test_source_artist_references_match(self) -> None:
        artists = {artist["artistId"]: artist for artist in self.artists}
        for artwork in self.artworks:
            artist = artists[artwork["artistId"]]
            self.assertEqual(artwork["sourceArtistId"], artist["sourceArtistId"])

    def test_source_artist_roles_are_preserved(self) -> None:
        roles = {record["sourceArtistRole"] for record in self.artworks}
        self.assertEqual(roles, {"Artist", "Maker", "Former Attribution"})
        by_id = {record["artworkId"]: record for record in self.artworks}
        self.assertEqual(by_id["met_13008"]["sourceArtistRole"], "Former Attribution")
        self.assertEqual(by_id["met_239479"]["sourceArtistRole"], "Maker")

    def test_source_artist_corrections(self) -> None:
        by_id = {record["artworkId"]: record for record in self.artworks}
        self.assertEqual(by_id["met_13008"]["sourceArtistId"], "162723")
        self.assertEqual(by_id["met_239479"]["sourceArtistId"], "163344")
        whistler = next(
            artist
            for artist in self.artists
            if artist["artistId"] == "artist_james_mcneill_whistler"
        )
        self.assertEqual(whistler["sourceArtistId"], "162723")

    def test_null_expectations(self) -> None:
        self.assertEqual(
            sum(1 for record in self.artworks if record["description"] is None),
            120,
        )
        self.assertEqual(
            sum(1 for record in self.artworks if record["creationDate"] is None),
            4,
        )
        self.assertEqual(
            sum(1 for record in self.artworks if record["artMovement"] is None),
            45,
        )
        self.assertEqual(
            sum(1 for artist in self.artists if artist["imageUrl"] is None),
            29,
        )
        self.assertEqual(
            sum(1 for artist in self.artists if artist["website"] is None),
            29,
        )

    def test_rembrandt_is_merged(self) -> None:
        ids = {artist["artistId"] for artist in self.artists}
        self.assertIn("artist_rembrandt", ids)
        self.assertNotIn("artist_rembrandt_rembrandt_van_rijn", ids)
        rembrandt = [record for record in self.artworks if record["artistId"] == "artist_rembrandt"]
        self.assertEqual(len(rembrandt), 10)
        self.assertEqual(
            {record["artworkId"] for record in rembrandt},
            {
                "met_334627",
                "met_343138",
                "met_354632",
                "met_354633",
                "met_354634",
                "met_437406",
                "met_437408",
                "met_437409",
                "met_437410",
                "met_437411",
            },
        )
        self.assertEqual(
            next(a for a in self.artists if a["artistId"] == "artist_rembrandt")[
                "biography"
            ],
            "Dutch, Leiden 1606–1669 Amsterdam",
        )

    def test_license_and_attribution(self) -> None:
        for artwork in self.artworks:
            self.assertTrue(artwork["isPublicDomain"])
            self.assertEqual(artwork["license"], "CC0")
            self.assertTrue(artwork["sourceUrl"].startswith("https://www.metmuseum.org/"))
            self.assertTrue(artwork["imageUrl"].startswith("https://images.metmuseum.org/"))
            self.assertTrue(artwork["creditLine"])

    def test_contract_report_passed(self) -> None:
        report = json.loads(self.contract_report_path.read_text(encoding="utf-8"))
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["artworkCount"], 120)
        self.assertEqual(report["artistCount"], 29)
        self.assertEqual(report["imagesChecked"], 120)
        self.assertEqual(report["imagesDecoded"], 120)
        self.assertEqual(report["publicDomainCount"], 120)
        self.assertEqual(report["sourceAttributionCount"], 120)


if __name__ == "__main__":
    unittest.main()

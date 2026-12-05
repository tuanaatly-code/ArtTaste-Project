from __future__ import annotations

import copy
import io
import json
import os
import sys
import unittest
from contextlib import redirect_stdout
from datetime import datetime, timezone
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = REPO_ROOT / "data" / "scripts"
sys.path.insert(0, str(SCRIPTS))

import migrate_catalog_to_production as migration  # noqa: E402

TS = datetime(2026, 12, 5, tzinfo=timezone.utc)


class FakeSnapshot:
    def __init__(self, exists: bool) -> None:
        self.exists = exists


class FakeReference:
    def __init__(self, db: "FakeDb", collection: str, document_id: str) -> None:
        self.db = db
        self.collection = collection
        self.document_id = document_id

    def get(self) -> FakeSnapshot:
        return FakeSnapshot(self.document_id in self.db.data[self.collection])


class FakeBatch:
    def __init__(self, db: "FakeDb") -> None:
        self.db = db
        self.operations: list[tuple[FakeReference, dict]] = []

    def create(self, reference: FakeReference, data: dict) -> None:
        if reference.document_id in self.db.data[reference.collection]:
            raise RuntimeError("already exists")
        self.operations.append((reference, copy.deepcopy(data)))

    def commit(self) -> None:
        if self.db.fail_commit:
            raise RuntimeError("simulated batch failure")
        self.db.batch_sizes.append(len(self.operations))
        for reference, data in self.operations:
            if reference.document_id in self.db.data[reference.collection]:
                raise RuntimeError("race conflict")
            self.db.data[reference.collection][reference.document_id] = data
            self.db.write_log.append(
                (reference.collection, reference.document_id)
            )
        self.operations.clear()


class FakeCollection:
    def __init__(self, db: "FakeDb", name: str) -> None:
        self.db = db
        self.name = name

    def document(self, document_id: str) -> FakeReference:
        return FakeReference(self.db, self.name, document_id)


class FakeDb:
    def __init__(self) -> None:
        self.data: dict[str, dict] = {"artists": {}, "artworks": {}}
        self.write_log: list[tuple[str, str]] = []
        self.batch_sizes: list[int] = []
        self.fail_commit = False

    def collection(self, name: str) -> FakeCollection:
        return FakeCollection(self, name)

    def batch(self) -> FakeBatch:
        return FakeBatch(self)


class ProductionMigrationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.artists = json.loads(
            (REPO_ROOT / "data" / "curated" / "artists.json").read_text(
                encoding="utf-8"
            )
        )
        cls.artworks = json.loads(
            (REPO_ROOT / "data" / "curated" / "artworks.json").read_text(
                encoding="utf-8"
            )
        )

    def plan(self):
        return migration.build_plan(
            self.artists,
            self.artworks,
            timestamp=TS,
        )

    def test_fixed_production_target(self) -> None:
        self.assertEqual(migration.PROJECT_ID, "arttaste-5f8bc")
        self.assertEqual(migration.DATABASE_ID, "(default)")
        self.assertEqual(migration.ALLOWED_COLLECTIONS, ("artists", "artworks"))

    def test_emulator_environment_is_rejected(self) -> None:
        with mock.patch.dict(
            os.environ,
            {"FIRESTORE_EMULATOR_HOST": "127.0.0.1:8080"},
            clear=False,
        ):
            with self.assertRaises(migration.MigrationConfigurationError):
                migration._assert_safe_environment()

    def test_dry_run_is_default_and_does_not_initialize_firebase(self) -> None:
        output = io.StringIO()
        with mock.patch.object(
            migration,
            "initialize_production_db",
            side_effect=AssertionError("dry-run must not initialize Firebase"),
        ):
            with redirect_stdout(output):
                result = migration.main([])
        self.assertEqual(result, 0)
        self.assertIn("DRY RUN", output.getvalue())
        self.assertIn("Artists: 29", output.getvalue())
        self.assertIn("Artworks: 120", output.getvalue())
        self.assertIn("Writes: 0", output.getvalue())

    def test_apply_requires_explicit_flag(self) -> None:
        with mock.patch.object(
            migration,
            "initialize_production_db",
            side_effect=AssertionError("no flag must not initialize Firebase"),
        ):
            with redirect_stdout(io.StringIO()):
                self.assertEqual(migration.main([]), 0)

    def test_collection_allowlist_rejects_other_collections(self) -> None:
        for collection in ("users", "interactions", "sponsored_content"):
            with self.assertRaises(migration.MigrationConfigurationError):
                migration._assert_collection(collection)

    def test_document_ids_are_preserved_and_import_only_fields_added(self) -> None:
        plan = self.plan()
        artist_ids = {
            item.document_id
            for item in plan.documents
            if item.collection == "artists"
        }
        artwork_ids = {
            item.document_id
            for item in plan.documents
            if item.collection == "artworks"
        }
        self.assertEqual(artist_ids, {a["artistId"] for a in self.artists})
        self.assertEqual(artwork_ids, {a["artworkId"] for a in self.artworks})
        for item in plan.documents:
            self.assertEqual(item.data["schemaVersion"], 1)
            self.assertEqual(item.data["createdAt"], TS)
            self.assertEqual(item.data["updatedAt"], TS)

    def test_duplicate_source_ids_are_rejected(self) -> None:
        artists = copy.deepcopy(self.artists)
        artists.append(copy.deepcopy(artists[0]))
        with self.assertRaises(migration.MigrationValidationError):
            migration.build_plan(artists, self.artworks, timestamp=TS)

    def test_unresolved_artist_reference_is_rejected(self) -> None:
        artworks = copy.deepcopy(self.artworks)
        artworks[0]["artistId"] = "artist_missing"
        with self.assertRaises(migration.MigrationValidationError):
            migration.build_plan(self.artists, artworks, timestamp=TS)

    def test_existing_document_conflict_stops_before_writes(self) -> None:
        db = FakeDb()
        db.data["artists"]["artist_rembrandt"] = {"existing": True}
        with self.assertRaises(migration.MigrationConflictError):
            migration.apply_create_only(db, self.plan())
        self.assertEqual(db.write_log, [])
        self.assertEqual(db.batch_sizes, [])

    def test_apply_creates_only_artists_and_artworks(self) -> None:
        db = FakeDb()
        with mock.patch.object(
            migration,
            "initialize_production_db",
            return_value=db,
        ), mock.patch.object(migration, "_server_timestamp", return_value=TS):
            output = io.StringIO()
            with redirect_stdout(output):
                result = migration.main(["--apply"])
        self.assertEqual(result, 0)
        self.assertEqual(set(db.data), {"artists", "artworks"})
        self.assertEqual(len(db.data["artists"]), 29)
        self.assertEqual(len(db.data["artworks"]), 120)
        self.assertEqual(len(db.write_log), 149)
        self.assertTrue(all(collection in {"artists", "artworks"} for collection, _ in db.write_log))

    def test_batch_chunking_is_bounded(self) -> None:
        plan = migration.MigrationPlan(
            tuple(
                migration.PlannedDocument(
                    "artists",
                    f"artist_test_{index}",
                    {"artistId": f"artist_test_{index}"},
                )
                for index in range(5)
            )
        )
        db = FakeDb()
        migration.apply_create_only(db, plan, batch_size=2)
        self.assertEqual(db.batch_sizes, [2, 2, 1])

    def test_batch_failure_reports_completed_count(self) -> None:
        plan = migration.MigrationPlan(
            (
                migration.PlannedDocument("artists", "artist_a", {"artistId": "artist_a"}),
                migration.PlannedDocument("artists", "artist_b", {"artistId": "artist_b"}),
            )
        )
        db = FakeDb()
        db.fail_commit = True
        with self.assertRaises(migration.MigrationExecutionError) as context:
            migration.apply_create_only(db, plan)
        self.assertEqual(context.exception.completed_documents, 0)
        self.assertEqual(db.write_log, [])

    def test_scope_never_accepts_arbitrary_project_or_collection(self) -> None:
        with self.assertRaises(SystemExit):
            migration.main(["--project", "demo-arttaste"])


if __name__ == "__main__":
    unittest.main()

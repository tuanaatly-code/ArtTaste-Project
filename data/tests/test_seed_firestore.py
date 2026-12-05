from __future__ import annotations

import copy
import io
import json
import os
import sys
import tempfile
import types
import unittest
from contextlib import redirect_stdout
from datetime import datetime, timezone
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = REPO_ROOT / "data" / "scripts"
sys.path.insert(0, str(SCRIPTS))

import seed_firestore as seed  # noqa: E402

TS1 = datetime(2026, 1, 1, tzinfo=timezone.utc)
TS2 = datetime(2026, 1, 2, tzinfo=timezone.utc)


class FakeDocument:
    def __init__(self, document_id: str, data: dict):
        self.id = document_id
        self._data = copy.deepcopy(data)

    def to_dict(self) -> dict:
        return copy.deepcopy(self._data)


class FakeReference:
    def __init__(self, collection: str, document_id: str):
        self.collection = collection
        self.document_id = document_id


class FakeBatch:
    def __init__(self, db: "FakeDb"):
        self.db = db
        self.operations: list[tuple[FakeReference, dict]] = []

    def set(self, reference: FakeReference, data: dict) -> None:
        self.operations.append((reference, copy.deepcopy(data)))

    def commit(self) -> None:
        if self.db.fail_commit:
            raise RuntimeError("simulated batch failure")
        self.db.batch_sizes.append(len(self.operations))
        for reference, data in self.operations:
            self.db.data[reference.collection][reference.document_id] = copy.deepcopy(data)
            self.db.write_log.append((reference.collection, reference.document_id))


class FakeCollection:
    def __init__(self, db: "FakeDb", name: str):
        self.db = db
        self.name = name

    def get(self) -> list[FakeDocument]:
        return [
            FakeDocument(document_id, data)
            for document_id, data in self.db.data[self.name].items()
        ]

    def document(self, document_id: str) -> FakeReference:
        return FakeReference(self.name, document_id)


class FakeDb:
    def __init__(self):
        self.data = {"artists": {}, "artworks": {}}
        self.write_log: list[tuple[str, str]] = []
        self.batch_sizes: list[int] = []
        self.fail_commit = False

    def collection(self, name: str) -> FakeCollection:
        return FakeCollection(self, name)

    def batch(self) -> FakeBatch:
        return FakeBatch(self)


class ImporterTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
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

    def import_with(self, db: FakeDb, timestamp: datetime = TS1) -> None:
        seed.import_to_emulator(
            self.artists,
            self.artworks,
            db=db,
            server_timestamp=timestamp,
            log=lambda _: None,
        )

    def test_canonical_dataset_validates(self):
        self.assertEqual(seed.validate_dataset(self.artworks, self.artists), [])

    def test_artists_are_imported_before_artworks(self):
        db = FakeDb()
        self.import_with(db)
        first_artwork = next(
            index
            for index, (collection, _) in enumerate(db.write_log)
            if collection == "artworks"
        )
        self.assertTrue(all(collection == "artists" for collection, _ in db.write_log[:first_artwork]))
        self.assertEqual(len(db.data["artists"]), 29)
        self.assertEqual(len(db.data["artworks"]), 120)

    def test_batch_sizes_never_exceed_400(self):
        db = FakeDb()
        self.import_with(db)
        self.assertTrue(all(size <= 400 for size in db.batch_sizes))

    def test_chunking_helper_handles_more_than_400(self):
        batches = list(seed.chunks(list(range(801)), 400))
        self.assertEqual([len(batch) for batch in batches], [400, 400, 1])

    def test_empty_collection_is_safe(self):
        db = FakeDb()
        self.assertEqual(
            seed.import_collection(
                db,
                "artists",
                [],
                "artistId",
                TS1,
                log=lambda _: None,
            ),
            0,
        )
        self.assertEqual(db.data["artists"], {})
        self.assertEqual(db.batch_sizes, [])

    def test_timestamps_preserve_created_at_and_refresh_updated_at(self):
        db = FakeDb()
        self.import_with(db, timestamp=TS1)
        first_artist = db.data["artists"]["artist_rembrandt"]
        self.assertEqual(first_artist["createdAt"], TS1)
        self.assertEqual(first_artist["updatedAt"], TS1)

        self.import_with(db, timestamp=TS2)
        updated_artist = db.data["artists"]["artist_rembrandt"]
        self.assertEqual(updated_artist["createdAt"], TS1)
        self.assertEqual(updated_artist["updatedAt"], TS2)
        self.assertEqual(len(db.data["artists"]), 29)
        self.assertEqual(len(db.data["artworks"]), 120)

    def test_reimport_is_idempotent(self):
        db = FakeDb()
        self.import_with(db, timestamp=TS1)
        ids_before = {
            "artists": set(db.data["artists"]),
            "artworks": set(db.data["artworks"]),
        }
        self.import_with(db, timestamp=TS2)
        self.assertEqual(set(db.data["artists"]), ids_before["artists"])
        self.assertEqual(set(db.data["artworks"]), ids_before["artworks"])
        self.assertEqual(len(db.data["artists"]), 29)
        self.assertEqual(len(db.data["artworks"]), 120)

    def test_post_import_verification(self):
        db = FakeDb()
        self.import_with(db)
        self.assertEqual(
            seed.verify_import(db, self.artists, self.artworks),
            [],
        )

        db.data["artists"]["artist_rembrandt"]["schemaVersion"] = 2
        errors = seed.verify_import(db, self.artists, self.artworks)
        self.assertTrue(any("schemaVersion" in error for error in errors))

    def test_verification_rejects_noncanonical_ordinary_role(self):
        db = FakeDb()
        self.import_with(db)
        db.data["artworks"]["met_13209"]["sourceArtistRole"] = "Maker"
        errors = seed.verify_import(db, self.artists, self.artworks)
        self.assertTrue(any("sourceArtistRole is not the canonical" in error for error in errors))

    def test_verification_rejects_null_timestamps(self):
        db = FakeDb()
        self.import_with(db)
        db.data["artworks"]["met_13209"]["createdAt"] = None
        errors = seed.verify_import(db, self.artists, self.artworks)
        self.assertTrue(any("createdAt is missing, null, or invalid" in error for error in errors))

    def test_timezone_aware_timestamp_is_valid(self):
        self.assertTrue(seed.is_valid_timestamp(TS1))
        self.assertTrue(seed.is_valid_timestamp(TS1.astimezone(timezone.utc)))

    def test_timezone_naive_timestamp_is_invalid(self):
        naive = TS1.replace(tzinfo=None)
        self.assertFalse(seed.is_valid_timestamp(naive))
        self.assertFalse(seed.is_valid_timestamp(None))

    def test_verification_rejects_naive_timestamp(self):
        db = FakeDb()
        self.import_with(db)
        db.data["artworks"]["met_13209"]["createdAt"] = TS1.replace(tzinfo=None)
        errors = seed.verify_import(db, self.artists, self.artworks)
        self.assertTrue(any("createdAt is missing, null, or invalid" in error for error in errors))

    def test_verification_rejects_missing_or_invalid_timestamps(self):
        db = FakeDb()
        self.import_with(db)
        del db.data["artworks"]["met_13209"]["updatedAt"]
        db.data["artworks"]["met_13211"]["createdAt"] = "not-a-timestamp"
        errors = seed.verify_import(db, self.artists, self.artworks)
        self.assertTrue(any("updatedAt is missing, null, or invalid" in error for error in errors))
        self.assertTrue(any("createdAt is missing, null, or invalid" in error for error in errors))

    def test_invalid_existing_created_at_is_repaired(self):
        db = FakeDb()
        db.data["artists"]["artist_rembrandt"] = {
            "createdAt": TS1.replace(tzinfo=None),
            "legacyField": "remove-me",
        }
        logs: list[str] = []
        seed.import_to_emulator(
            self.artists,
            self.artworks,
            db=db,
            server_timestamp=TS2,
            log=logs.append,
        )
        self.assertEqual(db.data["artists"]["artist_rembrandt"]["createdAt"], TS2)
        self.assertTrue(any("repairing" in line for line in logs))
        self.assertEqual(seed.verify_import(db, self.artists, self.artworks), [])

    def test_null_existing_created_at_is_repaired(self):
        db = FakeDb()
        db.data["artists"]["artist_rembrandt"] = {"createdAt": None}
        logs: list[str] = []
        seed.import_to_emulator(
            self.artists,
            self.artworks,
            db=db,
            server_timestamp=TS2,
            log=logs.append,
        )
        self.assertEqual(db.data["artists"]["artist_rembrandt"]["createdAt"], TS2)
        self.assertTrue(any("repairing" in line for line in logs))

    def test_invalid_dataset_aborts_before_initialization(self):
        with mock.patch.object(
            seed,
            "initialize_emulator_db",
            side_effect=AssertionError("must not initialize"),
        ):
            with self.assertRaises(seed.DatasetValidationError):
                seed.import_to_emulator([], [])

    def test_bad_artist_reference_is_rejected(self):
        artworks = copy.deepcopy(self.artworks)
        artworks[0]["artistId"] = "artist_missing"
        errors = seed.validate_dataset(artworks, self.artists)
        self.assertTrue(any("no artist record" in error for error in errors))

    def test_invalid_source_role_is_rejected(self):
        artworks = copy.deepcopy(self.artworks)
        artworks[0]["sourceArtistRole"] = "Unknown"
        errors = seed.validate_dataset(artworks, self.artists)
        self.assertTrue(any("sourceArtistRole" in error for error in errors))

    def test_rembrandt_regression_is_rejected(self):
        artists = copy.deepcopy(self.artists)
        artists.append(
            {
                "artistId": "artist_rembrandt_rembrandt_van_rijn",
                "name": "Rembrandt (Rembrandt van Rijn)",
                "biography": None,
                "imageUrl": None,
                "website": None,
                "artistType": "individual",
                "sourceArtistId": "162297",
            }
        )
        errors = seed.validate_dataset(self.artworks, artists)
        self.assertTrue(any("Rembrandt" in error for error in errors))

    def test_license_and_public_domain_are_enforced(self):
        artworks = copy.deepcopy(self.artworks)
        artworks[0]["license"] = "Public Domain"
        artworks[1]["isPublicDomain"] = False
        errors = seed.validate_dataset(artworks, self.artists)
        self.assertTrue(any("CC0" in error for error in errors))
        self.assertTrue(any("isPublicDomain" in error for error in errors))

    def test_missing_rembrandt_artwork_is_rejected(self):
        artworks = copy.deepcopy(self.artworks)
        artworks = [
            artwork
            for artwork in artworks
            if artwork["artworkId"] != "met_334627"
        ]
        errors = seed.validate_dataset(artworks, self.artists)
        self.assertTrue(any("missing artworks" in error for error in errors))

    def test_unrelated_rembrandt_artwork_is_rejected(self):
        artworks = copy.deepcopy(self.artworks)
        artwork = next(item for item in artworks if item["artworkId"] == "met_13209")
        artwork["artistId"] = "artist_rembrandt"
        artwork["sourceArtistId"] = seed.REMBRANDT_SOURCE_ID
        errors = seed.validate_dataset(artworks, self.artists)
        self.assertTrue(any("unexpected artworks" in error for error in errors))

    def test_incorrect_rembrandt_source_id_is_rejected(self):
        artists = copy.deepcopy(self.artists)
        rembrandt = next(
            artist for artist in artists if artist["artistId"] == "artist_rembrandt"
        )
        rembrandt["sourceArtistId"] = "999"
        errors = seed.validate_dataset(self.artworks, artists)
        self.assertTrue(
            any("artist_rembrandt.sourceArtistId" in error for error in errors)
        )

    def test_duplicate_artist_source_id_is_rejected_after_import(self):
        db = FakeDb()
        self.import_with(db)
        db.data["artists"]["artist_frans_hals"]["sourceArtistId"] = (
            seed.REMBRANDT_SOURCE_ID
        )
        errors = seed.verify_import(db, self.artists, self.artworks)
        self.assertTrue(any("sourceArtistId values are not unique" in error for error in errors))

    def test_dry_run_does_not_initialize_admin(self):
        with mock.patch.object(
            seed,
            "initialize_emulator_db",
            side_effect=AssertionError("must not initialize"),
        ):
            output = io.StringIO()
            with redirect_stdout(output):
                result = seed.main([])
        self.assertEqual(result, 0)
        self.assertIn("DRY RUN", output.getvalue())
        self.assertIn("No Firebase Admin initialization", output.getvalue())

    def test_missing_emulator_host_fails_before_admin(self):
        with mock.patch.dict(os.environ, {}, clear=True):
            with self.assertRaises(seed.EmulatorConfigurationError):
                seed.initialize_emulator_db()

    def test_loopback_emulator_hosts_are_allowed(self):
        for host in ("localhost:8080", "127.0.0.1:8080", "[::1]:8080"):
            with mock.patch.dict(
                os.environ,
                {"FIRESTORE_EMULATOR_HOST": host},
            ):
                self.assertEqual(seed._check_emulator_environment(), host)

    def test_non_loopback_and_malformed_hosts_are_rejected(self):
        rejected = (
            "firestore.googleapis.com:443",
            "example.com:8080",
            "proxy.local:8080",
            "localhost",
            "localhost:notaport",
            "localhost:70000",
            "::1:8080",
            "[::1]",
            "http://localhost:8080",
        )
        for host in rejected:
            with mock.patch.dict(
                os.environ,
                {"FIRESTORE_EMULATOR_HOST": host},
            ):
                with self.assertRaises(seed.EmulatorConfigurationError):
                    seed._check_emulator_environment()

    def test_emulator_initialization_is_demo_project_only(self):
        fake_google = types.ModuleType("google")
        fake_auth = types.ModuleType("google.auth")
        fake_credentials = types.ModuleType("google.auth.credentials")
        fake_exceptions = types.ModuleType("google.auth.exceptions")

        class FakeAnonymousCredentials:
            pass

        class FakeDefaultCredentialsError(Exception):
            pass

        fake_credentials.AnonymousCredentials = FakeAnonymousCredentials
        fake_exceptions.DefaultCredentialsError = FakeDefaultCredentialsError
        fake_auth.credentials = fake_credentials
        fake_auth.exceptions = fake_exceptions
        fake_google.auth = fake_auth

        fake_app = SimpleNamespace(project_id=seed.DEMO_PROJECT_ID)
        fake_firebase = types.ModuleType("firebase_admin")
        fake_firebase._apps = {}
        fake_firebase.initialize_app = mock.Mock(return_value=fake_app)
        fake_firestore = types.ModuleType("firebase_admin.firestore")
        fake_firestore.client = mock.Mock(return_value=object())
        fake_firebase.firestore = fake_firestore

        with mock.patch.dict(
            sys.modules,
            {
                "google": fake_google,
                "google.auth": fake_auth,
                "google.auth.credentials": fake_credentials,
                "google.auth.exceptions": fake_exceptions,
                "firebase_admin": fake_firebase,
                "firebase_admin.firestore": fake_firestore,
            },
        ), mock.patch.dict(
            os.environ,
            {"FIRESTORE_EMULATOR_HOST": "127.0.0.1:8080"},
        ):
            seed.initialize_emulator_db()

        fake_firebase.initialize_app.assert_called_once()
        args, kwargs = fake_firebase.initialize_app.call_args
        self.assertIsInstance(args[0], FakeAnonymousCredentials)
        self.assertEqual(kwargs["options"], {"projectId": seed.DEMO_PROJECT_ID})
        fake_firestore.client.assert_called_once_with(app=fake_app)

    def test_pre_existing_admin_app_is_rejected_before_client(self):
        fake_google = types.ModuleType("google")
        fake_auth = types.ModuleType("google.auth")
        fake_credentials = types.ModuleType("google.auth.credentials")
        fake_exceptions = types.ModuleType("google.auth.exceptions")
        fake_credentials.AnonymousCredentials = object
        fake_exceptions.DefaultCredentialsError = RuntimeError
        fake_auth.credentials = fake_credentials
        fake_auth.exceptions = fake_exceptions
        fake_google.auth = fake_auth

        fake_firebase = types.ModuleType("firebase_admin")
        fake_firebase._apps = {"[DEFAULT]": object()}
        fake_firebase.initialize_app = mock.Mock()
        fake_firestore = types.ModuleType("firebase_admin.firestore")
        fake_firestore.client = mock.Mock()
        fake_firebase.firestore = fake_firestore

        with mock.patch.dict(
            sys.modules,
            {
                "google": fake_google,
                "google.auth": fake_auth,
                "google.auth.credentials": fake_credentials,
                "google.auth.exceptions": fake_exceptions,
                "firebase_admin": fake_firebase,
                "firebase_admin.firestore": fake_firestore,
            },
        ), mock.patch.dict(
            os.environ,
            {"FIRESTORE_EMULATOR_HOST": "127.0.0.1:8080"},
        ):
            with self.assertRaises(seed.EmulatorConfigurationError):
                seed.initialize_emulator_db()

        fake_firebase.initialize_app.assert_not_called()
        fake_firestore.client.assert_not_called()

    def test_expected_admin_initialization_error_is_wrapped(self):
        fake_google = types.ModuleType("google")
        fake_auth = types.ModuleType("google.auth")
        fake_credentials = types.ModuleType("google.auth.credentials")
        fake_exceptions = types.ModuleType("google.auth.exceptions")
        fake_credentials.AnonymousCredentials = object
        fake_exceptions.DefaultCredentialsError = RuntimeError
        fake_auth.credentials = fake_credentials
        fake_auth.exceptions = fake_exceptions
        fake_google.auth = fake_auth

        fake_firebase = types.ModuleType("firebase_admin")
        fake_firebase._apps = {}
        fake_firebase.initialize_app = mock.Mock(side_effect=ValueError("bad config"))
        fake_firestore = types.ModuleType("firebase_admin.firestore")
        fake_firestore.client = mock.Mock()
        fake_firebase.firestore = fake_firestore

        with mock.patch.dict(
            sys.modules,
            {
                "google": fake_google,
                "google.auth": fake_auth,
                "google.auth.credentials": fake_credentials,
                "google.auth.exceptions": fake_exceptions,
                "firebase_admin": fake_firebase,
                "firebase_admin.firestore": fake_firestore,
            },
        ), mock.patch.dict(
            os.environ,
            {"FIRESTORE_EMULATOR_HOST": "127.0.0.1:8080"},
        ):
            with self.assertRaises(seed.ImportExecutionError):
                seed.initialize_emulator_db()
        fake_firestore.client.assert_not_called()

    def test_batch_failure_is_reported(self):
        db = FakeDb()
        db.fail_commit = True
        with self.assertRaises(seed.BatchImportError):
            seed.import_to_emulator(
                self.artists,
                self.artworks,
                db=db,
                server_timestamp=TS1,
                log=lambda _: None,
            )

    def test_main_emulator_missing_host_returns_nonzero(self):
        with mock.patch.dict(os.environ, {}, clear=True):
            output = io.StringIO()
            with redirect_stdout(output):
                result = seed.main(["--emulator"])
        self.assertEqual(result, 1)
        self.assertIn("IMPORT FAILED", output.getvalue())

    def test_invalid_input_aborts_before_writes(self):
        with tempfile.TemporaryDirectory() as temp_dir:
            temp = Path(temp_dir)
            artists_path = temp / "artists.json"
            artworks_path = temp / "artworks.json"
            artists_path.write_text("[]", encoding="utf-8")
            artworks_path.write_text("[]", encoding="utf-8")
            with mock.patch.object(
                seed,
                "initialize_emulator_db",
                side_effect=AssertionError("must not initialize"),
            ):
                output = io.StringIO()
                with redirect_stdout(output):
                    result = seed.main(
                        [
                            "--artists",
                            str(artists_path),
                            "--artworks",
                            str(artworks_path),
                            "--emulator",
                        ]
                    )
        self.assertEqual(result, 1)
        self.assertIn("Refusing to import invalid data", output.getvalue())


if __name__ == "__main__":
    unittest.main()

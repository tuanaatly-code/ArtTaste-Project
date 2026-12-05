from __future__ import annotations

import io
import sys
import unittest
import urllib.error
from datetime import datetime, timezone
from pathlib import Path
from unittest.mock import patch

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = REPO_ROOT / "data" / "scripts"
sys.path.insert(0, str(SCRIPTS))

import migrate_images_to_r2 as migration  # noqa: E402


def png_bytes(width: int = 2, height: int = 2) -> bytes:
    buffer = io.BytesIO()
    Image.new("RGB", (width, height), (20, 40, 60)).save(buffer, format="PNG")
    return buffer.getvalue()


def downloaded_png(source_url: str = "https://images.metmuseum.org/example.png"):
    return migration.validate_image_payload(
        png_bytes(),
        "image/png",
        source_url,
    )


class FakeDownloader:
    def __init__(self, image: migration.DownloadedImage | None = None) -> None:
        self.image = image or downloaded_png()
        self.calls: list[str] = []

    def download(self, url: str) -> migration.DownloadedImage:
        self.calls.append(url)
        return self.image


class ScriptedDownloader:
    def __init__(self, outcomes: list[object]) -> None:
        self.outcomes = outcomes
        self.calls: list[str] = []

    def download(self, url: str) -> migration.DownloadedImage:
        self.calls.append(url)
        outcome = self.outcomes.pop(0)
        if isinstance(outcome, BaseException):
            raise outcome
        return outcome  # type: ignore[return-value]


class FakeResponse:
    status = 200

    def __init__(self, data: bytes) -> None:
        self.data = data
        self.headers = {"Content-Type": "image/png"}

    def read(self, _size: int) -> bytes:
        return self.data

    def __enter__(self):
        return self

    def __exit__(self, *_args) -> None:
        return None


class FakeStorage:
    def __init__(self) -> None:
        self.objects: dict[str, dict] = {}
        self.put_attempts = 0
        self.fail_first_put = False

    def head(self, key: str) -> dict | None:
        return self.objects.get(key)

    def put(self, key, data, content_type, metadata) -> None:
        self.put_attempts += 1
        if self.fail_first_put:
            self.fail_first_put = False
            raise RuntimeError("simulated transient upload failure")
        self.objects[key] = {
            "ContentLength": len(data),
            "ContentType": content_type,
            "Metadata": dict(metadata),
        }


def artwork_record() -> dict:
    return {
        "artworkId": "met_1001",
        "imageUrl": "https://images.metmuseum.org/example.png",
        "sourceUrl": "https://www.metmuseum.org/art/collection/search/1001",
        "license": "CC0",
        "creditLine": "Gift",
    }


def commons_record(license_name: str = "CC BY-SA 4.0") -> dict:
    license_url = {
        "CC BY-SA 4.0": "https://creativecommons.org/licenses/by-sa/4.0/",
        "CC BY-SA 3.0": "https://creativecommons.org/licenses/by-sa/3.0/",
        "CC0": "https://creativecommons.org/publicdomain/zero/1.0/",
    }[license_name]
    return {
        "artworkId": "commons_example",
        "artistId": "artist_example",
        "artist": "Example Artist",
        "title": "Example",
        "sourceType": "wikimedia_commons",
        "sourceUrl": "https://commons.wikimedia.org/wiki/File:Example.jpg",
        "sourceImageUrl": "https://upload.wikimedia.org/wikipedia/commons/example.jpg",
        "sourceFileId": "File:Example.jpg",
        "license": license_name,
        "licenseUrl": license_url,
        "attribution": "Example Artist, via Wikimedia Commons",
        "redistributionAllowed": True,
        "commercialUseAllowed": True,
        "shareAlike": license_name != "CC0",
        "imageModified": False,
    }


class ImagePayloadTests(unittest.TestCase):
    def test_valid_image_payload(self) -> None:
        downloaded = downloaded_png()

        self.assertEqual(downloaded.content_type, "image/png")
        self.assertEqual(downloaded.extension, "png")
        self.assertEqual(len(downloaded.sha256), 64)

    def test_html_with_200_style_metadata_is_rejected(self) -> None:
        with self.assertRaises(migration.ImageDownloadError):
            migration.validate_image_payload(
                b"<html>Request unsuccessful. Incapsula</html>",
                "text/html",
                "https://images.metmuseum.org/example.jpg",
            )

    def test_invalid_image_content_is_rejected(self) -> None:
        with self.assertRaises(migration.ImageDownloadError):
            migration.validate_image_payload(
                b"not an image",
                "image/jpeg",
                "https://images.metmuseum.org/example.jpg",
            )


class RetryPolicyTests(unittest.TestCase):
    URL = "https://upload.wikimedia.org/wikipedia/commons/example.jpg"

    def test_retry_after_delta_seconds(self) -> None:
        self.assertEqual(migration.parse_retry_after("17"), 17.0)

    def test_retry_after_http_date(self) -> None:
        now = datetime(2026, 11, 21, 12, 0, 0, tzinfo=timezone.utc)
        self.assertEqual(
            migration.parse_retry_after(
                "Sat, 21 Nov 2026 12:00:30 GMT",
                now=now,
            ),
            30.0,
        )

    def test_429_with_retry_after_waits_once_then_retries(self) -> None:
        downloader = ScriptedDownloader(
            [
                migration.RateLimitError(
                    "rate limited",
                    retry_after="9",
                    retry_after_seconds=9.0,
                ),
                downloaded_png(),
            ]
        )
        sleeps: list[float] = []

        result = migration.download_with_retries(
            downloader,
            self.URL,
            retries=3,
            sleep=sleeps.append,
            jitter=lambda: 0.0,
        )

        self.assertEqual(result.content_type, "image/png")
        self.assertEqual(len(downloader.calls), 2)
        self.assertEqual(sleeps, [9.0])

    def test_429_without_retry_after_is_not_retried(self) -> None:
        downloader = ScriptedDownloader(
            [migration.RateLimitError("rate limited", retry_after=None)]
        )
        sleeps: list[float] = []

        with self.assertRaises(migration.RateLimitError) as raised:
            migration.download_with_retries(
                downloader,
                self.URL,
                sleep=sleeps.append,
                jitter=lambda: 0.0,
            )

        self.assertEqual(downloader.calls, [self.URL])
        self.assertEqual(sleeps, [])
        self.assertEqual(raised.exception.attempts, 1)

    def test_429_retry_after_above_max_is_not_retried(self) -> None:
        downloader = ScriptedDownloader(
            [
                migration.RateLimitError(
                    "rate limited",
                    retry_after="9999",
                    retry_after_seconds=migration.MAX_RETRY_AFTER_SECONDS + 1,
                )
            ]
        )
        sleeps: list[float] = []

        with self.assertRaises(migration.RateLimitError) as raised:
            migration.download_with_retries(
                downloader,
                self.URL,
                sleep=sleeps.append,
                jitter=lambda: 0.0,
            )

        self.assertEqual(downloader.calls, [self.URL])
        self.assertEqual(sleeps, [])
        self.assertIn("safe maximum", str(raised.exception))

    def test_429_is_retried_at_most_once(self) -> None:
        downloader = ScriptedDownloader(
            [
                migration.RateLimitError(
                    "rate limited",
                    retry_after="1",
                    retry_after_seconds=1.0,
                ),
                migration.RateLimitError(
                    "rate limited again",
                    retry_after="1",
                    retry_after_seconds=1.0,
                ),
                downloaded_png(),
            ]
        )
        sleeps: list[float] = []

        with self.assertRaises(migration.RateLimitError) as raised:
            migration.download_with_retries(
                downloader,
                self.URL,
                retries=5,
                sleep=sleeps.append,
                jitter=lambda: 0.0,
            )

        self.assertEqual(len(downloader.calls), 2)
        self.assertEqual(sleeps, [1.0])
        self.assertEqual(raised.exception.attempts, 2)

    def test_transient_timeout_and_5xx_use_bounded_backoff(self) -> None:
        downloader = ScriptedDownloader(
            [
                migration.TransientImageDownloadError("timed out"),
                migration.TransientImageDownloadError("HTTP 503", status=503),
                downloaded_png(),
            ]
        )
        sleeps: list[float] = []

        result = migration.download_with_retries(
            downloader,
            self.URL,
            retries=3,
            sleep=sleeps.append,
            jitter=lambda: 0.0,
        )

        self.assertEqual(result.content_type, "image/png")
        self.assertEqual(len(downloader.calls), 3)
        self.assertEqual(sleeps, [1.0, 2.0])

    def test_http_429_downloader_captures_retry_after(self) -> None:
        error = urllib.error.HTTPError(
            self.URL,
            429,
            "Too Many Requests",
            {"Retry-After": "8"},
            None,
        )
        downloader = migration.HttpImageDownloader()
        with patch.object(migration.urllib.request, "urlopen", side_effect=error):
            with self.assertRaises(migration.RateLimitError) as raised:
                downloader.download(self.URL)

        self.assertEqual(raised.exception.status, 429)
        self.assertEqual(raised.exception.retry_after, "8")
        self.assertEqual(raised.exception.retry_after_seconds, 8.0)

    def test_configured_user_agent_is_sent(self) -> None:
        captured = {}

        def fake_urlopen(request, timeout):
            captured["agent"] = request.get_header("User-agent")
            captured["timeout"] = timeout
            return FakeResponse(png_bytes())

        with patch.dict(
            migration.os.environ,
            {"R2_MIGRATION_USER_AGENT": "ArtTasteTest/1.0 (test@example.org)"},
        ):
            agent = migration.configured_user_agent()
            with patch.object(
                migration.urllib.request,
                "urlopen",
                side_effect=fake_urlopen,
            ):
                migration.HttpImageDownloader(user_agent=agent).download(self.URL)

        self.assertEqual(agent, "ArtTasteTest/1.0 (test@example.org)")
        self.assertEqual(captured["agent"], agent)

    def test_failure_report_includes_retry_diagnostics(self) -> None:
        downloader = ScriptedDownloader(
            [
                migration.RateLimitError(
                    "rate limited",
                    retry_after="3",
                    retry_after_seconds=3.0,
                )
            ]
        )
        migrator = migration.ImageMigrator(
            downloader=downloader,
            storage=FakeStorage(),
            public_base_url="https://images.example.r2.dev",
            retries=1,
        )

        result = migrator.migrate(commons_record(), perform_upload=True)
        report = migration.build_report([result])

        self.assertEqual(result.status, "failed")
        self.assertEqual(result.httpStatus, 429)
        self.assertEqual(result.retryAfter, "3")
        self.assertEqual(result.attempts, 1)
        self.assertEqual(report["results"][0]["httpStatus"], 429)
        self.assertEqual(report["results"][0]["retryAfter"], "3")
        self.assertEqual(report["results"][0]["attempts"], 1)


class MigrationTests(unittest.TestCase):
    def test_missing_source_url_fails_without_download(self) -> None:
        downloader = FakeDownloader()
        migrator = migration.ImageMigrator(
            downloader=downloader,
            storage=FakeStorage(),
            public_base_url="https://images.example.r2.dev",
        )

        result = migrator.migrate({"artworkId": "met_1001"}, perform_upload=True)

        self.assertEqual(result.status, "failed")
        self.assertIn("source image URL", result.error or "")
        self.assertEqual(downloader.calls, [])

    def test_upload_preserves_provenance_and_builds_patch(self) -> None:
        downloader = FakeDownloader()
        storage = FakeStorage()
        migrator = migration.ImageMigrator(
            downloader=downloader,
            storage=storage,
            public_base_url="https://images.example.r2.dev/",
        )

        result = migrator.migrate(artwork_record(), perform_upload=True)

        self.assertEqual(result.status, "uploaded")
        self.assertEqual(result.key, "artworks/met_1001.png")
        self.assertEqual(
            result.sourceImageUrl,
            "https://images.metmuseum.org/example.png",
        )
        self.assertEqual(
            result.deliveryImageUrl,
            "https://images.example.r2.dev/artworks/met_1001.png",
        )
        self.assertIn("artworks/met_1001.png", storage.objects)
        object_metadata = storage.objects["artworks/met_1001.png"]["Metadata"]
        self.assertEqual(
            object_metadata["source-image-url"],
            result.sourceImageUrl,
        )
        self.assertEqual(object_metadata["artwork-id"], "met_1001")
        patch = migration.build_patch([result])
        self.assertEqual(
            patch,
            [
                {
                    "artworkId": "met_1001",
                    "imageUrl": result.deliveryImageUrl,
                    "sourceImageUrl": result.sourceImageUrl,
                }
            ],
        )

    def test_retry_recovers_from_transient_upload_failure(self) -> None:
        storage = FakeStorage()
        storage.fail_first_put = True
        migrator = migration.ImageMigrator(
            downloader=FakeDownloader(),
            storage=storage,
            public_base_url="https://images.example.r2.dev",
            retries=2,
        )

        result = migrator.migrate(artwork_record(), perform_upload=True)

        self.assertEqual(result.status, "uploaded")
        self.assertEqual(storage.put_attempts, 2)

    def test_second_run_reuses_verified_object(self) -> None:
        storage = FakeStorage()
        migrator = migration.ImageMigrator(
            downloader=FakeDownloader(),
            storage=storage,
            public_base_url="https://images.example.r2.dev",
        )

        first = migrator.migrate(artwork_record(), perform_upload=True)
        second = migrator.migrate(artwork_record(), perform_upload=True)

        self.assertEqual(first.status, "uploaded")
        self.assertEqual(second.status, "skipped_existing")
        self.assertEqual(storage.put_attempts, 1)

    def test_existing_different_object_is_not_overwritten(self) -> None:
        storage = FakeStorage()
        storage.objects["artworks/met_1001.png"] = {
            "ContentLength": 1,
            "ContentType": "image/png",
            "Metadata": {"sha256": "different"},
        }
        migrator = migration.ImageMigrator(
            downloader=FakeDownloader(),
            storage=storage,
            public_base_url="https://images.example.r2.dev",
        )

        result = migrator.migrate(artwork_record(), perform_upload=True)

        self.assertEqual(result.status, "failed")
        self.assertIn("already exists", result.error or "")
        self.assertEqual(storage.put_attempts, 0)

    def test_dry_run_does_not_download(self) -> None:
        downloader = FakeDownloader()
        migrator = migration.ImageMigrator(
            downloader=downloader,
            storage=None,
            public_base_url="https://images.example.r2.dev",
        )

        result = migrator.migrate(artwork_record(), perform_upload=False)

        self.assertEqual(result.status, "planned")
        self.assertEqual(result.key, "artworks/met_1001.png")
        self.assertEqual(downloader.calls, [])

    def test_met_legacy_license_validation_is_preserved(self) -> None:
        self.assertEqual(
            migration.validate_source_record(artwork_record()),
            "met_museum",
        )

    def test_commons_cc_by_sa_requires_attribution_and_permissions(self) -> None:
        record = commons_record()

        self.assertEqual(
            migration.validate_source_record(record),
            "wikimedia_commons",
        )
        result = migration.ImageMigrator(
            downloader=FakeDownloader(),
            storage=FakeStorage(),
            public_base_url="https://images.example.r2.dev",
        ).migrate(record, perform_upload=True)

        self.assertEqual(result.status, "uploaded")
        self.assertEqual(result.provenance["license"], "CC BY-SA 4.0")
        self.assertEqual(result.provenance["attribution"], record["attribution"])
        self.assertTrue(result.provenance["shareAlike"])

    def test_commons_missing_license_is_rejected(self) -> None:
        record = commons_record()
        record.pop("license")
        with self.assertRaises(migration.MigrationError):
            migration.validate_source_record(record)

    def test_commons_unsupported_license_is_rejected(self) -> None:
        record = commons_record()
        record["license"] = "CC BY-NC 4.0"
        record["licenseUrl"] = "https://creativecommons.org/licenses/by-nc/4.0/"
        with self.assertRaises(migration.MigrationError):
            migration.validate_source_record(record)

    def test_commons_invalid_source_page_is_rejected(self) -> None:
        record = commons_record()
        record["sourceUrl"] = "https://example.com/not-a-commons-page"
        with self.assertRaises(migration.MigrationError):
            migration.validate_source_record(record)

    def test_commons_cc0_has_no_share_alike_obligation(self) -> None:
        record = commons_record("CC0")
        self.assertEqual(
            migration.validate_source_record(record),
            "wikimedia_commons",
        )
        self.assertFalse(record["shareAlike"])

    def test_commons_patch_preserves_provenance(self) -> None:
        record = commons_record()
        result = migration.ImageMigrator(
            downloader=FakeDownloader(),
            storage=FakeStorage(),
            public_base_url="https://images.example.r2.dev",
        ).migrate(record, perform_upload=True)

        patch = migration.build_patch([result])
        self.assertEqual(patch[0]["sourceType"], "wikimedia_commons")
        self.assertEqual(patch[0]["licenseUrl"], record["licenseUrl"])
        self.assertEqual(patch[0]["sourceFileId"], record["sourceFileId"])
        self.assertEqual(patch[0]["attribution"], record["attribution"])

    def test_pilot_manifest_is_complete_and_license_valid(self) -> None:
        manifest_path = REPO_ROOT / "data" / "pilots" / "commons_contemporary_pilot.json"
        candidates = migration.load_artworks(manifest_path)

        self.assertEqual(len(candidates), 15)
        for candidate in candidates:
            self.assertEqual(
                migration.validate_source_record(candidate),
                "wikimedia_commons",
            )
            self.assertTrue(candidate["redistributionAllowed"])
            self.assertTrue(candidate["commercialUseAllowed"])


if __name__ == "__main__":
    unittest.main()

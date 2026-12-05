"""Migrate canonical artwork images to Cloudflare R2.

Safety defaults:
- No writes happen unless ``--upload`` is supplied.
- The canonical dataset is never modified.
- R2 objects use stable keys and are not overwritten unless explicitly allowed.
- HTML/WAF responses are rejected even when the HTTP status is 200.

This script never connects to Firestore. It can emit a JSON patch containing
the new delivery image URL and the preserved source image URL for a later,
reviewed Firestore update.
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import random
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from pathlib import Path
from typing import Any, Callable, Protocol, Sequence

from PIL import Image

from met_schema import COMMONS_LICENSES

DEFAULT_ARTWORKS = Path("data/curated/artworks.json")
DEFAULT_REPORT = Path("data/reports/r2-image-migration-report.json")
MAX_IMAGE_BYTES = 25 * 1024 * 1024
SUPPORTED_FORMATS = {"JPEG": "jpg", "PNG": "png", "WEBP": "webp", "GIF": "gif"}
IMAGE_CONTENT_TYPES = {
    "jpg": "image/jpeg",
    "png": "image/png",
    "webp": "image/webp",
    "gif": "image/gif",
}
USER_AGENT = (
    "ArtTasteImageMigration/1.0 "
    "(ArtTaste; Wikimedia Commons image migration)"
)
MAX_RETRY_AFTER_SECONDS = 120.0
TRANSIENT_BACKOFF_BASE_SECONDS = 1.0
TRANSIENT_BACKOFF_MAX_SECONDS = 8.0
TRANSIENT_HTTP_STATUSES = {500, 502, 503, 504}


class MigrationError(RuntimeError):
    """A migration step failed for a specific artwork."""


class ImageDownloadError(MigrationError):
    """The source did not return a valid image."""

    def __init__(
        self,
        message: str,
        *,
        status: int | None = None,
        retry_after: str | None = None,
        attempts: int | None = None,
    ) -> None:
        super().__init__(message)
        self.status = status
        self.retry_after = retry_after
        self.attempts = attempts


class RateLimitError(ImageDownloadError):
    """The source returned HTTP 429 with optional Retry-After metadata."""

    def __init__(
        self,
        message: str,
        *,
        retry_after: str | None = None,
        retry_after_seconds: float | None = None,
        attempts: int | None = None,
    ) -> None:
        super().__init__(
            message,
            status=429,
            retry_after=retry_after,
            attempts=attempts,
        )
        self.retry_after_seconds = retry_after_seconds


class TransientImageDownloadError(ImageDownloadError):
    """A network or server failure that is safe to retry with backoff."""


class UploadError(MigrationError):
    """R2 upload or verification failed."""


@dataclass(frozen=True)
class DownloadedImage:
    data: bytes
    content_type: str
    extension: str
    sha256: str
    source_url: str


@dataclass
class MigrationResult:
    artworkId: str
    status: str
    key: str
    sourceImageUrl: str | None
    deliveryImageUrl: str | None
    error: str | None = None
    sourceType: str | None = None
    provenance: dict[str, Any] | None = None
    httpStatus: int | None = None
    retryAfter: str | None = None
    attempts: int | None = None


class DownloaderProtocol(Protocol):
    def download(self, url: str) -> DownloadedImage:
        ...


class StorageProtocol(Protocol):
    def head(self, key: str) -> dict[str, Any] | None:
        ...

    def put(
        self,
        key: str,
        data: bytes,
        content_type: str,
        metadata: dict[str, str],
    ) -> None:
        ...


def _content_type_header(value: str) -> str:
    return value.split(";", 1)[0].strip().lower()


def validate_image_payload(
    data: bytes,
    content_type: str,
    source_url: str,
) -> DownloadedImage:
    """Reject HTML/WAF and undecodable content, then return image metadata."""
    if not data:
        raise ImageDownloadError(f"empty image response from {source_url}")
    if len(data) > MAX_IMAGE_BYTES:
        raise ImageDownloadError(f"image exceeds {MAX_IMAGE_BYTES} bytes")
    if not _content_type_header(content_type).startswith("image/"):
        raise ImageDownloadError(
            f"unexpected content type {content_type!r} from {source_url}"
        )

    try:
        with Image.open(io.BytesIO(data)) as image:
            image.verify()
        with Image.open(io.BytesIO(data)) as image:
            image.load()
            image_format = image.format
    except Exception as exc:
        raise ImageDownloadError(
            f"image decoding failed for {source_url}: {exc}"
        ) from exc

    extension = SUPPORTED_FORMATS.get(image_format or "")
    if extension is None:
        raise ImageDownloadError(
            f"unsupported image format {image_format!r} from {source_url}"
        )

    return DownloadedImage(
        data=data,
        content_type=IMAGE_CONTENT_TYPES[extension],
        extension=extension,
        sha256=hashlib.sha256(data).hexdigest(),
        source_url=source_url,
    )


def parse_retry_after(
    value: str | None,
    *,
    now: datetime | None = None,
) -> float | None:
    """Parse Retry-After delta-seconds or HTTP-date into seconds."""
    if value is None or not value.strip():
        return None
    text = value.strip()
    try:
        return max(0.0, float(text))
    except ValueError:
        pass
    try:
        retry_at = parsedate_to_datetime(text)
    except (TypeError, ValueError, OverflowError):
        return None
    if retry_at.tzinfo is None:
        retry_at = retry_at.replace(tzinfo=timezone.utc)
    current = now or datetime.now(timezone.utc)
    if current.tzinfo is None:
        current = current.replace(tzinfo=timezone.utc)
    return max(0.0, (retry_at - current).total_seconds())


def configured_user_agent() -> str:
    """Return an optional operator-supplied, contact-bearing User-Agent."""
    return os.environ.get("R2_MIGRATION_USER_AGENT", "").strip() or USER_AGENT


class HttpImageDownloader:
    """Fetch a public source image with deterministic headers."""

    def __init__(
        self,
        *,
        user_agent: str = USER_AGENT,
        referer: str | None = None,
        timeout: int = 30,
    ) -> None:
        self.user_agent = user_agent
        self.referer = referer
        self.timeout = timeout

    def download(self, url: str) -> DownloadedImage:
        parsed = urllib.parse.urlparse(url)
        if parsed.scheme != "https" or not parsed.netloc:
            raise ImageDownloadError("source image URL must be an absolute HTTPS URL")

        headers = {
            "User-Agent": self.user_agent,
            "Accept": "image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
        }
        if self.referer:
            headers["Referer"] = self.referer

        request = urllib.request.Request(url, headers=headers)
        try:
            with urllib.request.urlopen(request, timeout=self.timeout) as response:
                status = getattr(response, "status", 200)
                if status != 200:
                    raise ImageDownloadError(
                        f"source returned HTTP {status} for {url}",
                        status=status,
                    )
                content_type = response.headers.get("Content-Type", "")
                data = response.read(MAX_IMAGE_BYTES + 1)
        except urllib.error.HTTPError as exc:
            retry_after = exc.headers.get("Retry-After") if exc.headers else None
            if exc.code == 429:
                wait_seconds = parse_retry_after(retry_after)
                detail = (
                    f"; Retry-After={retry_after!r}"
                    if retry_after
                    else "; Retry-After missing"
                )
                raise RateLimitError(
                    f"source returned HTTP 429 for {url}{detail}",
                    retry_after=retry_after,
                    retry_after_seconds=wait_seconds,
                ) from exc
            error_type = (
                TransientImageDownloadError
                if exc.code in TRANSIENT_HTTP_STATUSES
                else ImageDownloadError
            )
            raise error_type(
                f"source returned HTTP {exc.code} for {url}",
                status=exc.code,
                retry_after=retry_after,
            ) from exc
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            raise TransientImageDownloadError(
                f"source request failed for {url}: {exc}"
            ) from exc

        return validate_image_payload(data, content_type, url)


def download_with_retries(
    downloader: DownloaderProtocol,
    url: str,
    *,
    retries: int = 3,
    sleep: Callable[[float], None] = time.sleep,
    jitter: Callable[[], float] | None = None,
) -> DownloadedImage:
    if retries < 1:
        raise ValueError("retries must be at least 1")
    if jitter is None:
        jitter = lambda: random.uniform(0.0, 0.25)

    rate_limit_retry_used = False
    last_error: Exception | None = None
    for attempt in range(1, retries + 1):
        try:
            return downloader.download(url)
        except RateLimitError as exc:
            exc.attempts = attempt
            last_error = exc
            if rate_limit_retry_used or attempt >= retries:
                raise
            if exc.retry_after_seconds is None:
                raise
            if exc.retry_after_seconds > MAX_RETRY_AFTER_SECONDS:
                raise RateLimitError(
                    f"HTTP 429 Retry-After "
                    f"{exc.retry_after_seconds:.0f}s exceeds the "
                    f"{MAX_RETRY_AFTER_SECONDS:.0f}s safe maximum; not retrying",
                    retry_after=exc.retry_after,
                    retry_after_seconds=exc.retry_after_seconds,
                    attempts=attempt,
                ) from exc
            sleep(exc.retry_after_seconds)
            rate_limit_retry_used = True
        except TransientImageDownloadError as exc:
            exc.attempts = attempt
            last_error = exc
            if attempt < retries:
                delay = min(
                    TRANSIENT_BACKOFF_BASE_SECONDS * (2 ** (attempt - 1)),
                    TRANSIENT_BACKOFF_MAX_SECONDS,
                )
                sleep(delay + max(0.0, jitter()))
        except ImageDownloadError as exc:
            exc.attempts = attempt
            raise
    assert last_error is not None
    raise last_error


class Boto3R2Storage:
    """Small S3-compatible R2 client used only by the upload path."""

    def __init__(self, client: Any, bucket: str) -> None:
        self.client = client
        self.bucket = bucket

    def head(self, key: str) -> dict[str, Any] | None:
        try:
            return self.client.head_object(Bucket=self.bucket, Key=key)
        except Exception as exc:
            code = getattr(exc, "response", {}).get("Error", {}).get("Code")
            if code in {"404", "NoSuchKey", "NotFound"}:
                return None
            raise UploadError(f"R2 HEAD failed for {key}: {exc}") from exc

    def put(
        self,
        key: str,
        data: bytes,
        content_type: str,
        metadata: dict[str, str],
    ) -> None:
        self.client.put_object(
            Bucket=self.bucket,
            Key=key,
            Body=data,
            ContentType=content_type,
            CacheControl="public, max-age=31536000, immutable",
            Metadata=metadata,
        )


def create_r2_storage_from_env() -> tuple[StorageProtocol, str]:
    """Build the R2 client and public base URL from environment variables."""
    access_key = os.environ.get("R2_ACCESS_KEY_ID", "").strip()
    secret_key = os.environ.get("R2_SECRET_ACCESS_KEY", "").strip()
    bucket = os.environ.get("R2_BUCKET", "").strip()
    endpoint = os.environ.get("R2_ENDPOINT_URL", "").strip()
    public_base = os.environ.get("R2_PUBLIC_BASE_URL", "").strip().rstrip("/")

    account_id = os.environ.get("R2_ACCOUNT_ID", "").strip()
    if not endpoint and account_id:
        endpoint = f"https://{account_id}.r2.cloudflarestorage.com"

    missing = [
        name
        for name, value in (
            ("R2_ACCESS_KEY_ID", access_key),
            ("R2_SECRET_ACCESS_KEY", secret_key),
            ("R2_BUCKET", bucket),
            ("R2_ENDPOINT_URL or R2_ACCOUNT_ID", endpoint),
            ("R2_PUBLIC_BASE_URL", public_base),
        )
        if not value
    ]
    if missing:
        raise MigrationError(
            "missing R2 configuration: " + ", ".join(sorted(missing))
        )

    parsed = urllib.parse.urlparse(public_base)
    if parsed.scheme != "https" or not parsed.netloc:
        raise MigrationError("R2_PUBLIC_BASE_URL must be an absolute HTTPS URL")

    try:
        import boto3  # type: ignore[import-not-found]
    except ImportError as exc:
        raise MigrationError(
            "boto3 is required for upload. Install data/scripts/requirements-import.txt"
        ) from exc

    client = boto3.client(
        "s3",
        endpoint_url=endpoint,
        aws_access_key_id=access_key,
        aws_secret_access_key=secret_key,
        region_name="auto",
    )
    return Boto3R2Storage(client, bucket), public_base


def source_image_url(record: dict[str, Any]) -> str | None:
    """Use explicit provenance first; legacy records use imageUrl as source."""
    value = record.get("sourceImageUrl") or record.get("imageUrl")
    return value.strip() if isinstance(value, str) and value.strip() else None


def validate_source_record(record: dict[str, Any]) -> str:
    """Validate source-specific rights before any download or upload.

    Met records retain their legacy behavior. Commons records require explicit
    license, attribution, source file, and permission metadata.
    """
    source_type = str(record.get("sourceType") or "").strip().lower()
    source = source_image_url(record)
    source_url = record.get("sourceUrl")
    if not source:
        raise MigrationError("source image URL is missing")
    parsed_source = urllib.parse.urlparse(source)
    if parsed_source.scheme != "https" or not parsed_source.netloc:
        raise MigrationError("source image URL must be an absolute HTTPS URL")

    if not source_type:
        if parsed_source.netloc == "images.metmuseum.org":
            source_type = "met_museum"
        elif parsed_source.netloc == "upload.wikimedia.org":
            source_type = "wikimedia_commons"
        else:
            raise MigrationError(
                f"unsupported source host without sourceType: {parsed_source.netloc}"
            )

    if source_type == "met_museum":
        if parsed_source.netloc != "images.metmuseum.org":
            raise MigrationError("Met sourceImageUrl must use images.metmuseum.org")
        if record.get("license") not in {"CC0", "Public Domain"}:
            raise MigrationError("Met source license must be CC0 or Public Domain")
        return source_type

    if source_type != "wikimedia_commons":
        raise MigrationError(f"unsupported sourceType: {source_type}")

    required = {
        "sourceFileId": "sourceFileId is required",
        "attribution": "attribution is required",
        "license": "license is required",
        "licenseUrl": "licenseUrl is required",
    }
    for field, message in required.items():
        value = record.get(field)
        if not isinstance(value, str) or not value.strip():
            raise MigrationError(message)

    parsed_page = urllib.parse.urlparse(str(source_url or ""))
    if (
        parsed_page.scheme != "https"
        or parsed_page.netloc != "commons.wikimedia.org"
        or not parsed_page.path.startswith("/wiki/File:")
    ):
        raise MigrationError(
            "sourceUrl must be a Commons File page (https://commons.wikimedia.org/wiki/File:...)"
        )
    if parsed_source.netloc != "upload.wikimedia.org":
        raise MigrationError(
            "Commons sourceImageUrl must be an upload.wikimedia.org file"
        )

    license_name = str(record["license"]).strip()
    expected_license_url = COMMONS_LICENSES.get(license_name)
    if expected_license_url is None:
        raise MigrationError(
            "unsupported Commons license; expected CC0, CC BY-SA 3.0, or CC BY-SA 4.0"
        )
    if str(record["licenseUrl"]).strip().rstrip("/") != expected_license_url.rstrip("/"):
        raise MigrationError("licenseUrl does not match the Commons license")

    for field in ("redistributionAllowed", "commercialUseAllowed"):
        if record.get(field) is not True:
            raise MigrationError(f"{field} must be true for R2 eligibility")
    share_alike = record.get("shareAlike")
    if not isinstance(share_alike, bool):
        raise MigrationError("shareAlike must be a boolean")
    if share_alike != (license_name != "CC0"):
        raise MigrationError("shareAlike does not match the Commons license")
    if not isinstance(record.get("imageModified"), bool):
        raise MigrationError("imageModified must be a boolean")

    return source_type


def provenance_for_record(record: dict[str, Any], source_type: str) -> dict[str, Any]:
    if source_type != "wikimedia_commons":
        return {}
    return {
        "sourceType": source_type,
        "sourceUrl": record["sourceUrl"],
        "sourceImageUrl": record["sourceImageUrl"],
        "sourceFileId": record["sourceFileId"],
        "license": record["license"],
        "licenseUrl": record["licenseUrl"],
        "attribution": record["attribution"],
        "redistributionAllowed": record["redistributionAllowed"],
        "commercialUseAllowed": record["commercialUseAllowed"],
        "shareAlike": record["shareAlike"],
        "imageModified": record["imageModified"],
    }


def planned_key(artwork_id: str, source_url: str) -> str:
    suffix = Path(urllib.parse.urlparse(source_url).path).suffix.lower()
    extension = suffix.lstrip(".") if suffix else "jpg"
    if extension == "jpeg":
        extension = "jpg"
    return f"artworks/{artwork_id}.{extension}"


def delivery_url(public_base_url: str, key: str) -> str:
    return f"{public_base_url.rstrip('/')}/{urllib.parse.quote(key, safe='/')}"


def upload_with_retries(
    storage: StorageProtocol,
    key: str,
    image: DownloadedImage,
    metadata: dict[str, str],
    *,
    retries: int = 3,
    sleep: Callable[[float], None] = time.sleep,
) -> None:
    if retries < 1:
        raise ValueError("retries must be at least 1")
    for attempt in range(1, retries + 1):
        try:
            storage.put(key, image.data, image.content_type, metadata)
            return
        except UploadError:
            raise
        except Exception as exc:
            if attempt >= retries:
                raise UploadError(f"R2 upload failed for {key}: {exc}") from exc
            sleep(min(0.5 * (2 ** (attempt - 1)), 3.0))


class ImageMigrator:
    def __init__(
        self,
        *,
        downloader: DownloaderProtocol,
        storage: StorageProtocol | None,
        public_base_url: str,
        retries: int = 3,
        overwrite_existing: bool = False,
        sleep: Callable[[float], None] = time.sleep,
        jitter: Callable[[], float] | None = None,
    ) -> None:
        self.downloader = downloader
        self.storage = storage
        self.public_base_url = public_base_url.rstrip("/")
        self.retries = retries
        self.overwrite_existing = overwrite_existing
        self.sleep = sleep
        self.jitter = jitter

    def migrate(self, record: dict[str, Any], *, perform_upload: bool) -> MigrationResult:
        artwork_id = str(record.get("artworkId") or "").strip()
        if not artwork_id:
            return MigrationResult(
                artworkId="<missing>",
                status="failed",
                key="",
                sourceImageUrl=None,
                deliveryImageUrl=None,
                error="artworkId is missing",
            )

        source = source_image_url(record)
        if source is None:
            return MigrationResult(
                artworkId=artwork_id,
                status="failed",
                key="",
                sourceImageUrl=None,
                deliveryImageUrl=None,
                error="source image URL is missing",
            )

        try:
            source_type = validate_source_record(record)
        except MigrationError as exc:
            return MigrationResult(
                artworkId=artwork_id,
                status="failed",
                key="",
                sourceImageUrl=source,
                deliveryImageUrl=None,
                error=str(exc),
            )

        expected_key = planned_key(artwork_id, source)
        if not perform_upload:
            return MigrationResult(
                artworkId=artwork_id,
                status="planned",
                key=expected_key,
                sourceImageUrl=source,
                deliveryImageUrl=delivery_url(self.public_base_url, expected_key),
                sourceType=source_type,
                provenance=provenance_for_record(record, source_type),
            )

        assert self.storage is not None
        try:
            image = download_with_retries(
                self.downloader,
                source,
                retries=self.retries,
                sleep=self.sleep,
                jitter=self.jitter,
            )
            key = f"artworks/{artwork_id}.{image.extension}"
            metadata = {
                "artwork-id": artwork_id,
                "sha256": image.sha256,
                "source-image-url": source,
                "content-type": image.content_type,
            }
            provenance = provenance_for_record(record, source_type)
            if provenance:
                metadata.update(
                    {
                        "source-type": str(provenance["sourceType"]),
                        "source-page": str(provenance["sourceUrl"]),
                        "source-file-id": str(provenance["sourceFileId"]),
                        "license": str(provenance["license"]),
                        "license-url": str(provenance["licenseUrl"]),
                        "attribution": str(provenance["attribution"]),
                        "share-alike": str(provenance["shareAlike"]).lower(),
                        "image-modified": str(provenance["imageModified"]).lower(),
                    }
                )

            existing = self.storage.head(key)
            if existing is not None:
                existing_metadata = existing.get("Metadata") or {}
                if (
                    existing_metadata.get("sha256") == image.sha256
                    and existing.get("ContentType") == image.content_type
                ):
                    return MigrationResult(
                        artworkId=artwork_id,
                        status="skipped_existing",
                        key=key,
                        sourceImageUrl=source,
                        deliveryImageUrl=delivery_url(self.public_base_url, key),
                        sourceType=source_type,
                        provenance=provenance_for_record(record, source_type),
                    )
                if not self.overwrite_existing:
                    raise UploadError(
                        f"{key} already exists with different content; "
                        "use --overwrite-existing only after review"
                    )

            upload_with_retries(
                self.storage,
                key,
                image,
                metadata,
                retries=self.retries,
            )

            verified = self.storage.head(key)
            if verified is None:
                raise UploadError(f"{key} is missing after upload")
            if verified.get("ContentLength") != len(image.data):
                raise UploadError(f"{key} content length verification failed")
            if verified.get("ContentType") != image.content_type:
                raise UploadError(f"{key} content type verification failed")
            if (verified.get("Metadata") or {}).get("sha256") != image.sha256:
                raise UploadError(f"{key} checksum verification failed")

            return MigrationResult(
                artworkId=artwork_id,
                status="uploaded",
                key=key,
                sourceImageUrl=source,
                deliveryImageUrl=delivery_url(self.public_base_url, key),
                sourceType=source_type,
                provenance=provenance_for_record(record, source_type),
            )
        except MigrationError as exc:
            return MigrationResult(
                artworkId=artwork_id,
                status="failed",
                key=expected_key,
                sourceImageUrl=source,
                deliveryImageUrl=None,
                error=str(exc),
                sourceType=source_type,
                httpStatus=getattr(exc, "status", None),
                retryAfter=getattr(exc, "retry_after", None),
                attempts=getattr(exc, "attempts", None),
            )


def build_report(results: Sequence[MigrationResult]) -> dict[str, Any]:
    counts: dict[str, int] = {}
    for result in results:
        counts[result.status] = counts.get(result.status, 0) + 1
    return {
        "total": len(results),
        "counts": counts,
        "results": [asdict(result) for result in results],
    }


def build_patch(results: Sequence[MigrationResult]) -> list[dict[str, Any]]:
    patch: list[dict[str, Any]] = []
    for result in results:
        if result.status not in {"uploaded", "skipped_existing"}:
            continue
        if not result.deliveryImageUrl or not result.sourceImageUrl:
            continue
        entry: dict[str, Any] = {
            "artworkId": result.artworkId,
            "imageUrl": result.deliveryImageUrl,
            "sourceImageUrl": result.sourceImageUrl,
        }
        if result.provenance:
            entry.update(result.provenance)
        patch.append(entry)
    return patch


def load_artworks(path: Path) -> list[dict[str, Any]]:
    payload = json.loads(path.read_text(encoding="utf-8"))
    if isinstance(payload, dict) and isinstance(payload.get("candidates"), list):
        payload = payload["candidates"]
    elif isinstance(payload, dict) and isinstance(payload.get("artworks"), list):
        payload = payload["artworks"]
    if not isinstance(payload, list) or not all(
        isinstance(record, dict) for record in payload
    ):
        raise MigrationError(
            f"{path} must contain a JSON array or an object with a candidates/artworks array"
        )
    return payload


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artworks", type=Path, default=DEFAULT_ARTWORKS)
    parser.add_argument(
        "--upload",
        action="store_true",
        help="Download and upload. Without this flag only a plan is produced.",
    )
    parser.add_argument("--limit", type=int, default=None)
    parser.add_argument("--retries", type=int, default=3)
    parser.add_argument("--overwrite-existing", action="store_true")
    parser.add_argument("--report", type=Path, default=DEFAULT_REPORT)
    parser.add_argument("--patch-output", type=Path, default=None)
    args = parser.parse_args(argv)

    try:
        records = load_artworks(args.artworks)
        if args.limit is not None:
            if args.limit < 1:
                raise MigrationError("--limit must be positive")
            records = records[: args.limit]

        if args.upload:
            storage, public_base = create_r2_storage_from_env()
            downloader = HttpImageDownloader(
                user_agent=configured_user_agent(),
                referer=os.environ.get("R2_MIGRATION_REFERER") or None,
            )
        else:
            storage = None
            public_base = os.environ.get(
                "R2_PUBLIC_BASE_URL", "https://<R2_PUBLIC_BASE_URL>"
            ).rstrip("/")
            downloader = HttpImageDownloader(user_agent=configured_user_agent())

        migrator = ImageMigrator(
            downloader=downloader,
            storage=storage,
            public_base_url=public_base,
            retries=args.retries,
            overwrite_existing=args.overwrite_existing,
        )
        results = [
            migrator.migrate(record, perform_upload=args.upload)
            for record in records
        ]
        report = build_report(results)
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(
            json.dumps(report, indent=2) + "\n",
            encoding="utf-8",
        )
        if args.patch_output is not None:
            args.patch_output.parent.mkdir(parents=True, exist_ok=True)
            args.patch_output.write_text(
                json.dumps(build_patch(results), indent=2) + "\n",
                encoding="utf-8",
            )

        print(json.dumps(report["counts"], sort_keys=True))
        print(f"report={args.report}")
        if args.patch_output is not None:
            print(f"patch={args.patch_output}")
        return 1 if report["counts"].get("failed", 0) else 0
    except (MigrationError, OSError, ValueError) as exc:
        print(f"MIGRATION FAILED: {exc}")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

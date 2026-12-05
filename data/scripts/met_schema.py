"""Shared schema and validation rules for the ArtTaste Met dataset.

This module deliberately uses only the Python standard library so the
dataset can be validated without Firebase, Flutter, or the recommendation
service.
"""

from __future__ import annotations

import csv
import re
import unicodedata
from datetime import datetime, timezone
from typing import Any
from urllib.parse import urlparse

ARTWORK_TYPES = {
    "painting",
    "photography",
    "sculpture",
    "digital_art",
    "drawing",
    "printmaking",
}

MOVEMENTS = {
    "impressionism",
    "post_impressionism",
    "surrealism",
    "cubism",
    "expressionism",
    "abstract_art",
    "baroque",
    "renaissance",
    "contemporary_art",
}

COLORS = {"warm", "cool", "pastel", "dark", "neutral"}

THEMES = {
    "nature",
    "portrait",
    "architecture",
    "landscape",
    "abstract",
    "mythology",
    "everyday_life",
}

PERIODS = {
    "renaissance",
    "baroque",
    "19th_century",
    "modern",
    "contemporary",
}

LICENSES = {"CC0", "Public Domain"}
COMMONS_LICENSES = {
    "CC0": "https://creativecommons.org/publicdomain/zero/1.0/",
    "CC BY-SA 3.0": "https://creativecommons.org/licenses/by-sa/3.0/",
    "CC BY-SA 4.0": "https://creativecommons.org/licenses/by-sa/4.0/",
}
SOURCE_ARTIST_ROLES = {"Artist", "Maker", "Former Attribution"}

SOURCE_MUSEUM = "The Metropolitan Museum of Art"
SOURCE_HOST = "www.metmuseum.org"
IMAGE_HOST = "images.metmuseum.org"

# Met classifications are not identical to the app's controlled vocabulary.
# The mapping is intentionally explicit; unrecognized categories are rejected
# instead of being guessed.
CLASSIFICATION_TYPES = {
    "paintings": "painting",
    "painting": "painting",
    "photographs": "photography",
    "photograph": "photography",
    "sculpture": "sculpture",
    "sculptures": "sculpture",
    "drawings": "drawing",
    "drawing": "drawing",
    "prints": "printmaking",
    "printmaking": "printmaking",
    "digital art": "digital_art",
}

PRINT_MEDIUM_TERMS = {
    "engraving",
    "etching",
    "lithograph",
    "woodcut",
    "aquatint",
    "drypoint",
    "mezzotint",
    "screenprint",
    "monotype",
}

THEME_TERMS = {
    "nature": {
        "nature",
        "trees",
        "tree",
        "plants",
        "plant",
        "flowers",
        "flower",
        "gardens",
        "garden",
        "animals",
        "animal",
        "birds",
        "bird",
        "seasons",
        "season",
        "fruit",
        "forest",
        "forests",
        "sky",
        "clouds",
        "sun",
        "moon",
    },
    "portrait": {
        "portrait",
        "portraits",
        "self-portrait",
        "self-portraits",
    },
    "architecture": {
        "architecture",
        "buildings",
        "building",
        "interiors",
        "interior",
        "churches",
        "church",
        "castles",
        "castle",
        "cities",
        "city",
        "cityscapes",
        "cityscape",
        "houses",
        "house",
        "palaces",
        "palace",
        "bridges",
        "bridge",
    },
    "landscape": {
        "landscape",
        "landscapes",
        "seascapes",
        "seascape",
        "mountains",
        "mountain",
        "rivers",
        "river",
        "views",
        "view",
    },
    "abstract": {
        "abstract",
        "abstraction",
        "non-figurative",
        "nonfigurative",
        "geometric",
    },
    "mythology": {
        "mythology",
        "mythological",
        "gods",
        "god",
        "goddesses",
        "goddess",
        "venus",
        "apollo",
        "diana",
        "hercules",
        "nymphs",
        "nymph",
        "satyrs",
        "satyr",
        "classical mythology",
    },
    "everyday_life": {
        "genre",
        "everyday life",
        "markets",
        "market",
        "domestic",
        "labor",
        "labour",
        "street scenes",
        "street scene",
        "taverns",
        "tavern",
        "cafes",
        "cafe",
    },
}

PERIOD_RANGES = (
    (1400, 1599, "renaissance"),
    (1600, 1749, "baroque"),
    (1800, 1899, "19th_century"),
    (1900, 1945, "modern"),
    (1946, 2100, "contemporary"),
)

YEAR_PATTERN = re.compile(r"\b(1[0-9]{3}|20[0-9]{2})\b")

# Broad compatibility ranges used to reject obvious anachronisms, such as a
# 19th-century reproduction being labelled as a Renaissance work because the
# source artist is Michelangelo. These are validation guardrails, not precise
# art-historical date ranges.
MOVEMENT_YEAR_RANGES = {
    "renaissance": (1400, 1650),
    "baroque": (1550, 1800),
    "impressionism": (1860, 1910),
    "post_impressionism": (1880, 1915),
    "expressionism": (1900, 1945),
    "cubism": (1905, 1930),
    "surrealism": (1920, 1960),
    "abstract_art": (1905, 1975),
    "contemporary_art": (1945, 2100),
}

MOVEMENT_PERIODS = {
    "renaissance": {"renaissance"},
    "baroque": {"baroque"},
    "impressionism": {"19th_century", "modern"},
    "post_impressionism": {"19th_century", "modern"},
    "expressionism": {"modern"},
    "cubism": {"modern"},
    "surrealism": {"modern"},
    "abstract_art": {"modern"},
    "contemporary_art": {"contemporary"},
}


def clean(value: Any) -> str | None:
    """Return a trimmed string or None for an empty value."""
    if value is None:
        return None
    text = str(value).strip()
    return text or None


def slugify(value: str) -> str:
    """Create a stable ASCII identifier from a human-readable name."""
    normalized = unicodedata.normalize("NFKD", value)
    ascii_text = normalized.encode("ascii", "ignore").decode("ascii")
    slug = re.sub(r"[^a-zA-Z0-9]+", "_", ascii_text).strip("_").lower()
    return slug or "unknown"


def make_artist_id(name: str) -> str:
    return f"artist_{slugify(name)}"


def parse_tags(raw: str | None) -> list[str]:
    """Met's CSV uses pipe-separated tags. Accept semicolons defensively."""
    if not raw:
        return []
    return [part.strip() for part in re.split(r"[|;]", raw) if part.strip()]


def map_artwork_type(
    classification: str | None,
    object_name: str | None,
    medium: str | None,
) -> str | None:
    """Map Met classification/object name/medium to the app vocabulary.

    Returns None when the record is not a supported artwork type. This is a
    rejection reason, not a reason to guess.
    """
    cls = (classification or "").strip().lower()
    obj = (object_name or "").strip().lower()
    med = (medium or "").strip().lower()

    if "digital" in cls or "digital" in obj or "digital" in med:
        return "digital_art"

    if "photograph" in cls or obj == "photograph":
        return "photography"

    if "sculpt" in cls or "sculpt" in obj:
        return "sculpture"

    if cls == "drawings and prints":
        if "print" in obj or any(term in med for term in PRINT_MEDIUM_TERMS):
            return "printmaking"
        if "drawing" in obj:
            return "drawing"
        return None

    if "print" in cls or "print" in obj:
        return "printmaking"
    if any(term in med for term in PRINT_MEDIUM_TERMS):
        return "printmaking"

    if "drawing" in cls or "drawing" in obj:
        return "drawing"

    if "painting" in cls or "painting" in obj:
        return "painting"

    return CLASSIFICATION_TYPES.get(cls)


def map_historical_period(begin_date: Any) -> str | None:
    """Derive a broad app period from a known object begin year."""
    try:
        year = int(str(begin_date).strip())
    except (TypeError, ValueError):
        return None

    if year <= 0:
        return None

    for start, end, period in PERIOD_RANGES:
        if start <= year <= end:
            return period
    return None


def parse_object_year(
    object_date: Any,
    begin_date: Any = None,
    end_date: Any = None,
) -> int | None:
    """Extract a usable object year without inventing one.

    Met's `objectBeginDate` is sometimes the artist's birth year rather than
    the artwork date. Prefer an explicit 4-digit year in `objectDate`
    (including ranges such as "ca. 1635–36"). Only fall back to begin/end
    dates when both map to the same broad period.
    """
    text = clean(object_date)
    if text:
        match = YEAR_PATTERN.search(text)
        if match:
            return int(match.group(1))

    begin_period = map_historical_period(begin_date)
    end_period = map_historical_period(end_date)
    if begin_period is not None and begin_period == end_period:
        try:
            return int(str(begin_date).strip())
        except (TypeError, ValueError):
            return None
    return None


def map_period_from_dates(
    object_date: Any,
    begin_date: Any = None,
    end_date: Any = None,
) -> str | None:
    year = parse_object_year(object_date, begin_date, end_date)
    if year is None:
        return None
    return map_historical_period(str(year))


def map_themes(tags: list[str]) -> list[str]:
    """Map explicit Met tags to the app's theme vocabulary."""
    normalized = {tag.strip().lower() for tag in tags if tag and tag.strip()}
    matched: set[str] = set()
    for theme, terms in THEME_TERMS.items():
        if normalized & terms:
            matched.add(theme)
    return [theme for theme in THEMES if theme in matched]


def movement_date_is_compatible(
    movement: str | None,
    begin_date: Any,
    object_date: Any = None,
    end_date: Any = None,
) -> bool:
    """Reject obvious anachronisms between an artist's movement and a work date."""
    if movement is None:
        return True
    year = parse_object_year(object_date, begin_date, end_date)
    if year is None:
        return True
    start, end = MOVEMENT_YEAR_RANGES[movement]
    return start <= year <= end


def validate_record(record: dict[str, Any], *, require_theme: bool = True) -> list[str]:
    """Return a list of validation errors. An empty list means valid."""
    if clean(record.get("sourceType")) == "wikimedia_commons":
        return _validate_commons_record(record, require_theme=require_theme)

    errors: list[str] = []

    def require(condition: bool, message: str) -> None:
        if not condition:
            errors.append(message)

    artwork_id = clean(record.get("artworkId"))
    artist_id = clean(record.get("artistId"))
    image_url = clean(record.get("imageUrl"))
    source_image_url = clean(record.get("sourceImageUrl"))
    source_url = clean(record.get("sourceUrl"))
    source_object_id = clean(record.get("sourceObjectId"))
    source_artist_id = clean(record.get("sourceArtistId"))
    source_artist_role = clean(record.get("sourceArtistRole"))

    require(bool(clean(record.get("title"))), "title is required")
    require(bool(clean(record.get("artist"))), "artist is required")
    require(bool(artist_id), "artistId is required")
    require(bool(image_url), "imageUrl is required")
    require(bool(source_url), "sourceUrl is required")
    require(bool(source_object_id), "sourceObjectId is required")

    if artwork_id is not None:
        require(bool(re.match(r"^met_\d+$", artwork_id)), "artworkId must match met_<objectID>")
    if artist_id is not None:
        require(
            bool(re.match(r"^artist_[a-z0-9_]+$", artist_id)),
            "artistId must match artist_<slug>",
        )
    if source_object_id is not None:
        require(source_object_id.isdigit(), "sourceObjectId must be numeric")
    if source_artist_id is not None:
        require(source_artist_id.isdigit(), "sourceArtistId must be numeric")
    if source_artist_role is not None:
        require(
            source_artist_role in SOURCE_ARTIST_ROLES,
            "sourceArtistRole must be a known Met role",
        )

    if source_image_url is not None:
        parsed = urlparse(source_image_url)
        require(parsed.scheme == "https", "sourceImageUrl must use HTTPS")
        require(
            parsed.netloc == IMAGE_HOST,
            f"sourceImageUrl host must be {IMAGE_HOST}",
        )

    if image_url is not None:
        parsed = urlparse(image_url)
        require(parsed.scheme == "https", "imageUrl must use HTTPS")
        if parsed.netloc == IMAGE_HOST:
            # Legacy canonical record: imageUrl is the original Met image.
            pass
        else:
            # Migrated delivery URL (for example R2). The original source image
            # must remain explicitly recorded for provenance.
            require(
                source_image_url is not None,
                "sourceImageUrl is required when imageUrl is not the Met image host",
            )

    if source_url is not None:
        parsed = urlparse(source_url)
        require(parsed.scheme == "https", "sourceUrl must use HTTPS")
        require(parsed.netloc == SOURCE_HOST, f"sourceUrl host must be {SOURCE_HOST}")

    require(record.get("isPublicDomain") is True, "isPublicDomain must be true")
    require(record.get("isSponsored") is False, "isSponsored must be false for museum data")
    require(record.get("sourceMuseum") == SOURCE_MUSEUM, "sourceMuseum must be the Met")
    require(clean(record.get("license")) in LICENSES, "license must be CC0 or Public Domain")
    require(
        clean(record.get("artworkType")) in ARTWORK_TYPES,
        "artworkType must be a controlled value",
    )

    movement = clean(record.get("artMovement"))
    if movement is not None:
        require(movement in MOVEMENTS, "artMovement must be a controlled value")

    period = clean(record.get("historicalPeriod"))
    if period is not None:
        require(period in PERIODS, "historicalPeriod must be a controlled value")
        if movement in MOVEMENT_PERIODS:
            require(
                period in MOVEMENT_PERIODS[movement],
                "historicalPeriod is inconsistent with artMovement",
            )

    colors = record.get("colors")
    require(isinstance(colors, list) and bool(colors), "colors must be a non-empty list")
    if isinstance(colors, list):
        require(set(colors).issubset(COLORS), "colors contains an unknown value")

    themes = record.get("themes")
    require(isinstance(themes, list), "themes must be a list")
    if isinstance(themes, list):
        require(set(themes).issubset(THEMES), "themes contains an unknown value")
        if require_theme:
            require(bool(themes), "themes must not be empty for the validated sample")

    for optional_text in ("description", "creationDate", "creditLine"):
        value = record.get(optional_text)
        require(value is None or isinstance(value, str), f"{optional_text} must be string or null")

    return errors


def _validate_commons_record(
    record: dict[str, Any],
    *,
    require_theme: bool = True,
) -> list[str]:
    """Validate a Commons-sourced artwork without weakening Met rules."""
    errors: list[str] = []

    def require(condition: bool, message: str) -> None:
        if not condition:
            errors.append(message)

    artwork_id = clean(record.get("artworkId"))
    artist_id = clean(record.get("artistId"))
    source_url = clean(record.get("sourceUrl"))
    source_image_url = clean(record.get("sourceImageUrl"))
    source_file_id = clean(record.get("sourceFileId"))
    license_name = clean(record.get("license"))
    license_url = clean(record.get("licenseUrl"))
    attribution = clean(record.get("attribution"))

    require(bool(clean(record.get("title"))), "title is required")
    require(bool(clean(record.get("artist"))), "artist is required")
    require(bool(artist_id), "artistId is required")
    require(bool(artwork_id), "artworkId is required")
    require(bool(source_url), "sourceUrl is required")
    require(bool(source_image_url), "sourceImageUrl is required")
    require(bool(source_file_id), "sourceFileId is required")
    require(bool(attribution), "attribution is required")

    if artwork_id is not None:
        require(
            bool(re.match(r"^commons_[a-z0-9_]+$", artwork_id)),
            "Commons artworkId must match commons_<slug>",
        )
    if source_url is not None:
        parsed = urlparse(source_url)
        require(parsed.scheme == "https", "sourceUrl must use HTTPS")
        require(
            parsed.netloc == "commons.wikimedia.org"
            and parsed.path.startswith("/wiki/File:"),
            "sourceUrl must be a Commons File page",
        )
    if source_image_url is not None:
        parsed = urlparse(source_image_url)
        require(parsed.scheme == "https", "sourceImageUrl must use HTTPS")
        require(
            parsed.netloc == "upload.wikimedia.org",
            "sourceImageUrl must be an upload.wikimedia.org file",
        )
    if license_name is not None:
        require(
            license_name in COMMONS_LICENSES,
            "Commons license must be CC0, CC BY-SA 3.0, or CC BY-SA 4.0",
        )
        if license_name in COMMONS_LICENSES:
            require(
                license_url == COMMONS_LICENSES[license_name],
                "licenseUrl does not match the Commons license",
            )
    else:
        require(False, "license is required")

    share_alike = record.get("shareAlike")
    require(isinstance(share_alike, bool), "shareAlike must be a boolean")
    if isinstance(share_alike, bool):
        require(
            share_alike == (license_name != "CC0"),
            "shareAlike must match the Commons license",
        )

    require(
        record.get("redistributionAllowed") is True,
        "redistributionAllowed must be true",
    )
    require(
        record.get("commercialUseAllowed") is True,
        "commercialUseAllowed must be true",
    )
    require(
        isinstance(record.get("imageModified"), bool),
        "imageModified must be a boolean",
    )
    require(
        record.get("isPublicDomain") is (license_name == "CC0"),
        "isPublicDomain must match the Commons license",
    )
    require(
        clean(record.get("sourceMuseum")) is not None,
        "sourceMuseum is required",
    )
    require(
        clean(record.get("metadataSource")) is not None,
        "metadataSource is required",
    )
    require(record.get("isSponsored") is False, "isSponsored must be false")

    colors = record.get("colors")
    require(isinstance(colors, list), "colors must be a list")
    if isinstance(colors, list):
        require(set(colors).issubset(COLORS), "colors contains an unknown value")

    themes = record.get("themes")
    require(isinstance(themes, list), "themes must be a list")
    if isinstance(themes, list):
        require(set(themes).issubset(THEMES), "themes contains an unknown value")

    artwork_type = clean(record.get("artworkType"))
    if artwork_type is not None:
        require(
            artwork_type in ARTWORK_TYPES,
            "artworkType must be a controlled value",
        )

    movement = clean(record.get("artMovement"))
    if movement is not None:
        require(movement in MOVEMENTS, "artMovement must be a controlled value")

    period = clean(record.get("historicalPeriod"))
    if period is not None:
        require(period in PERIODS, "historicalPeriod must be a controlled value")

    return errors


def load_artist_movements(path: str) -> dict[str, str | None]:
    """Load the reviewed artist-to-movement mapping."""
    mapping: dict[str, str | None] = {}
    with open(path, encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        expected = {"artist_name", "movement"}
        if not expected.issubset(set(reader.fieldnames or [])):
            raise ValueError(f"{path} must contain columns: {sorted(expected)}")

        for row in reader:
            name = clean(row.get("artist_name"))
            if not name:
                continue
            movement = clean(row.get("movement"))
            if movement is not None and movement not in MOVEMENTS:
                raise ValueError(f"Unknown movement '{movement}' for artist '{name}'")
            mapping[name] = movement
    return mapping


def now_utc_iso() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()

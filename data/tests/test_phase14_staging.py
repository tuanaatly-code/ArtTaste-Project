import json
from collections import Counter
from pathlib import Path
from urllib.parse import urlparse

import pytest

ROOT = Path(__file__).resolve().parents[2]
STAGING_DIR = ROOT / "data" / "curated" / "staging"
EXISTING_ARTWORKS = ROOT / "data" / "curated" / "artworks.json"
EXISTING_ARTISTS = ROOT / "data" / "curated" / "artists.json"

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
ARTWORK_TYPES = {
    "painting",
    "photography",
    "sculpture",
    "digital_art",
    "drawing",
    "printmaking",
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
PERIODS = {"renaissance", "baroque", "19th_century", "modern", "contemporary"}

REQUIRED_TEXT = {
    "artworkId",
    "title",
    "artist",
    "artistId",
    "imageUrl",
    "sourceImageUrl",
    "sourceMuseum",
    "sourceUrl",
    "creditLine",
    "license",
    "licenseUrl",
    "sourceObjectId",
    "sourceArtistId",
    "sourceArtistRole",
    "sourceType",
    "metadataSource",
}


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


@pytest.fixture(scope="module")
def staging_artworks():
    return load(STAGING_DIR / "phase14_artworks.json")


@pytest.fixture(scope="module")
def staging_artists():
    return load(STAGING_DIR / "phase14_artists.json")


@pytest.fixture(scope="module")
def existing_artworks():
    return load(EXISTING_ARTWORKS)


@pytest.fixture(scope="module")
def existing_artists():
    return load(EXISTING_ARTISTS)


def coverage(works):
    return {
        "movements": Counter(w.get("artMovement") for w in works if w.get("artMovement")),
        "artworkTypes": Counter(w.get("artworkType") for w in works),
        "colors": Counter(color for w in works for color in w.get("colors", [])),
        "themes": Counter(theme for w in works for theme in w.get("themes", [])),
        "periods": Counter(w.get("historicalPeriod") for w in works if w.get("historicalPeriod")),
    }


def test_staging_files_exist():
    assert (STAGING_DIR / "phase14_artworks.json").is_file()
    assert (STAGING_DIR / "phase14_artists.json").is_file()


def test_candidate_ids_are_unique_and_do_not_collide(staging_artworks, existing_artworks):
    existing_ids = {w["artworkId"] for w in existing_artworks}
    staging_ids = [w["artworkId"] for w in staging_artworks]
    assert len(staging_ids) == len(set(staging_ids))
    assert not (set(staging_ids) & existing_ids)


def test_artist_ids_are_unique_and_do_not_collide(staging_artists, existing_artists):
    existing_ids = {a["artistId"] for a in existing_artists}
    staging_ids = [a["artistId"] for a in staging_artists]
    assert len(staging_ids) == len(set(staging_ids))
    assert not (set(staging_ids) & existing_ids)


def test_every_artwork_has_a_known_artist(staging_artworks, staging_artists, existing_artists):
    known = {a["artistId"] for a in staging_artists} | {a["artistId"] for a in existing_artists}
    for work in staging_artworks:
        assert work["artistId"] in known, work["artworkId"]


def test_required_fields_and_types(staging_artworks):
    for work in staging_artworks:
        missing = REQUIRED_TEXT - set(work)
        assert not missing, f"{work.get('artworkId')}: {sorted(missing)}"
        for field in REQUIRED_TEXT:
            assert isinstance(work[field], str) and work[field], f"{work['artworkId']}: {field}"
        assert work["isPublicDomain"] is True
        assert work["isSponsored"] is False
        assert work["schemaVersion"] == 1
        assert work["license"] == "CC0"
        assert work["licenseUrl"] == "https://creativecommons.org/publicdomain/zero/1.0/"


def test_categories_are_canonical(staging_artworks):
    for work in staging_artworks:
        assert work["artworkType"] in ARTWORK_TYPES
        assert work.get("artMovement") is None or work["artMovement"] in MOVEMENTS
        assert set(work.get("colors", [])).issubset(COLORS)
        assert set(work.get("themes", [])).issubset(THEMES)
        assert work.get("historicalPeriod") is None or work["historicalPeriod"] in PERIODS


def test_image_urls_are_https_and_source_hosted(staging_artworks):
    for work in staging_artworks:
        for field in ("imageUrl", "sourceImageUrl"):
            parsed = urlparse(work[field])
            assert parsed.scheme == "https", work["artworkId"]
            assert parsed.netloc == "openaccess-cdn.clevelandart.org", work["artworkId"]


def test_source_metadata_and_license_evidence(staging_artworks):
    for work in staging_artworks:
        assert work["sourceMuseum"] == "The Cleveland Museum of Art"
        assert work["sourceType"] == "cleveland"
        assert work["metadataSource"].startswith("Cleveland Museum of Art Open Access API")
        assert work["sourceUrl"].startswith("https://clevelandart.org/art/")
        assert work["sourceObjectId"]
        assert work["creditLine"]
        assert work["sourceArtistRole"] == "Artist"


def test_coverage_after_staging_is_exactly_documented(
    staging_artworks, existing_artworks
):
    combined = existing_artworks + staging_artworks
    cov = coverage(combined)

    assert len(combined) == 128
    assert cov["movements"]["cubism"] == 4
    assert cov["movements"]["abstract_art"] == 1
    assert cov["movements"]["surrealism"] == 0
    assert cov["movements"]["contemporary_art"] == 0
    assert cov["movements"]["expressionism"] == 5
    assert cov["movements"]["impressionism"] == 16
    assert cov["movements"]["post_impressionism"] == 19
    assert cov["movements"]["baroque"] == 20
    assert cov["movements"]["renaissance"] == 15

    assert cov["themes"]["abstract"] == 2
    assert cov["themes"]["mythology"] == 5
    assert cov["themes"]["everyday_life"] == 5

    assert cov["artworkTypes"]["digital_art"] == 0
    for artwork_type in ("painting", "photography", "sculpture", "drawing", "printmaking"):
        assert cov["artworkTypes"][artwork_type] >= 5

    assert cov["periods"]["contemporary"] == 0


def test_new_artist_count_and_artist_source_ids(staging_artists):
    assert len(staging_artists) == 7
    for artist in staging_artists:
        assert artist["artistType"] == "individual"
        assert artist["sourceArtistId"]
        assert artist["schemaVersion"] == 1


def test_target_status_is_not_overstated(staging_artworks, existing_artworks):
    """Regression guard: the staging batch must not claim full coverage."""
    combined = existing_artworks + staging_artworks
    cov = coverage(combined)
    assert cov["movements"]["cubism"] < 5
    assert cov["movements"]["abstract_art"] < 5
    assert cov["movements"]["surrealism"] < 5
    assert cov["movements"]["contemporary_art"] < 5
    assert cov["themes"]["abstract"] < 5
    assert cov["artworkTypes"]["digital_art"] < 5

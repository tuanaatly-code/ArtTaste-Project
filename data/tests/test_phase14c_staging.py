import json
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[2]
STAGING = ROOT / "data" / "curated" / "staging"
APP_SOURCE = ROOT / "app" / "lib" / "features" / "catalog" / "presentation" / "artwork_image.dart"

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
TYPES = {"painting", "photography", "sculpture", "digital_art", "drawing", "printmaking"}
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


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def headers_for(url: str):
    """Proposed host-scoped header selection; not wired into production yet."""
    parsed = urlparse(url)
    if parsed.netloc == "www.artic.edu" and parsed.path.startswith("/iiif/2/"):
        return {
            "User-Agent": "ArtTaste/1.0 (art discovery app)",
            "AIC-User-Agent": "ArtTaste/1.0 (art discovery app)",
        }
    return {"User-Agent": "ArtTaste/1.0 (art discovery app)"}


def test_aic_headers_are_added_only_for_aic_iiif():
    headers = headers_for(
        "https://www.artic.edu/iiif/2/abc/full/843,/0/default.jpg"
    )
    assert headers["User-Agent"] == "ArtTaste/1.0 (art discovery app)"
    assert headers["AIC-User-Agent"] == "ArtTaste/1.0 (art discovery app)"


def test_non_aic_requests_keep_existing_header_only():
    for url in (
        "https://openaccess-cdn.clevelandart.org/1967.215/1967.215_web.jpg",
        "https://images.metmuseum.org/CRDImages/ep/original/DP145927.jpg",
        "https://example.org/image.jpg",
    ):
        assert headers_for(url) == {
            "User-Agent": "ArtTaste/1.0 (art discovery app)"
        }


def test_aic_lookalike_host_does_not_receive_header():
    headers = headers_for("https://www.artic.edu.evil.example/image.jpg")
    assert "AIC-User-Agent" not in headers


def test_current_artwork_image_source_contract_is_unchanged():
    source = APP_SOURCE.read_text(encoding="utf-8")
    assert "'User-Agent': artworkImageUserAgent" in source
    assert "httpHeaders: artworkHeadersFor(url)" in source
    assert "errorWidget: (context, url, error) => const _ImageFallback()" in source
    assert "CachedNetworkImage(" in source
    assert "AIC-User-Agent" in source


def test_phase14c_aic_candidates_are_unique_and_valid():
    production = load(ROOT / "data" / "curated" / "artworks.json")
    phase14 = load(STAGING / "phase14_artworks.json")
    phase14b = load(STAGING / "phase14b_artworks.json")
    candidates = load(STAGING / "phase14c_artworks.json")
    artists = load(STAGING / "phase14c_artists.json")
    existing_artists = load(ROOT / "data" / "curated" / "artists.json")

    prior_ids = {w["artworkId"] for w in production + phase14 + phase14b}
    ids = [w["artworkId"] for w in candidates]
    assert len(candidates) == 7
    assert len(ids) == len(set(ids))
    assert not (set(ids) & prior_ids)
    assert all(w["sourceType"] == "artic" for w in candidates)
    assert all(w["isPublicDomain"] is True for w in candidates)
    assert all(w["license"] == "Public Domain" for w in candidates)
    assert all(w["imageUrl"].startswith("https://www.artic.edu/iiif/2/") for w in candidates)

    known_artists = {a["artistId"] for a in existing_artists + artists}
    for work in candidates:
        assert work["artistId"] in known_artists
        assert work["artworkType"] in TYPES
        assert work.get("artMovement") is None or work["artMovement"] in MOVEMENTS
        assert set(work.get("themes", [])) <= THEMES
        assert work.get("historicalPeriod") is None or work["historicalPeriod"] in PERIODS
        assert work["sourceObjectId"]
        assert work["creditLine"]
        assert work["metadataSource"].startswith("Art Institute of Chicago API")


def test_phase14c_painting_and_movement_coverage():
    production = load(ROOT / "data" / "curated" / "artworks.json")
    phase14 = load(STAGING / "phase14_artworks.json")
    candidates = load(STAGING / "phase14c_artworks.json")
    combined = production + phase14 + candidates

    assert len(combined) == 135
    assert sum(w["artworkType"] == "painting" for w in combined) == 53

    cubism = [w for w in combined if w.get("artMovement") == "cubism"]
    abstract = [w for w in combined if w.get("artMovement") == "abstract_art"]
    surrealism = [w for w in combined if w.get("artMovement") == "surrealism"]
    contemporary = [w for w in combined if w.get("artMovement") == "contemporary_art"]
    abstract_theme = [w for w in combined if "abstract" in w.get("themes", [])]

    assert len(cubism) == 7
    assert sum(w["artworkType"] == "painting" for w in cubism) == 5
    assert len(abstract) == 1
    assert sum(w["artworkType"] == "painting" for w in abstract) == 1
    assert len(surrealism) == 0
    assert len(contemporary) == 0
    assert len(abstract_theme) == 6
    assert sum(w["artworkType"] == "painting" for w in abstract_theme) == 2

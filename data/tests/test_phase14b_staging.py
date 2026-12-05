import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STAGING = ROOT / "data" / "curated" / "staging"
EXISTING = ROOT / "data" / "curated" / "artworks.json"


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def test_phase14b_staging_has_no_unverified_additions():
    """Phase 14B found no new candidate that passed rights/image/metadata checks."""
    assert load(STAGING / "phase14b_artworks.json") == []
    assert load(STAGING / "phase14b_artists.json") == []


def test_phase14b_preserves_phase14_staging():
    phase14 = load(STAGING / "phase14_artworks.json")
    assert len(phase14) == 8
    assert all(w["isPublicDomain"] for w in phase14)
    assert all(w["license"] == "CC0" for w in phase14)
    assert all("openaccess-cdn.clevelandart.org" in w["imageUrl"] for w in phase14)


def test_combined_painting_specific_counts_are_unchanged():
    existing = load(EXISTING)
    phase14 = load(STAGING / "phase14_artworks.json")
    phase14b = load(STAGING / "phase14b_artworks.json")
    combined = existing + phase14 + phase14b

    assert len(combined) == 128
    paintings = [w for w in combined if w.get("artworkType") == "painting"]
    assert len(paintings) == 49

    cubism = [w for w in combined if w.get("artMovement") == "cubism"]
    abstract = [w for w in combined if w.get("artMovement") == "abstract_art"]
    surrealism = [w for w in combined if w.get("artMovement") == "surrealism"]
    contemporary = [
        w for w in combined if w.get("artMovement") == "contemporary_art"
    ]
    digital = [w for w in combined if w.get("artworkType") == "digital_art"]

    assert len(cubism) == 4
    assert sum(w["artworkType"] == "painting" for w in cubism) == 2
    assert len(abstract) == 1
    assert sum(w["artworkType"] == "painting" for w in abstract) == 1
    assert len(surrealism) == 0
    assert len(contemporary) == 0
    assert len(digital) == 0

    abstract_theme = [w for w in combined if "abstract" in w.get("themes", [])]
    assert len(abstract_theme) == 2
    assert sum(w["artworkType"] == "painting" for w in abstract_theme) == 1


def test_no_aic_images_are_staged():
    for name in ("phase14_artworks.json", "phase14b_artworks.json"):
        for work in load(STAGING / name):
            assert "artic.edu" not in work["imageUrl"]

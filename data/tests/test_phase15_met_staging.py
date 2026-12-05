import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STAGING = ROOT / "data" / "curated" / "staging"
EXISTING = ROOT / "data" / "curated" / "artworks.json"
EXISTING_ARTISTS = ROOT / "data" / "curated" / "artists.json"


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def test_met_ids_unique_and_valid():
    production = load(EXISTING)
    phase14 = load(STAGING / "phase14_artworks.json")
    phase14b = load(STAGING / "phase14b_artworks.json")
    phase14c = load(STAGING / "phase14c_artworks.json")
    met = load(STAGING / "phase15_met_artworks.json")
    artists = load(STAGING / "phase15_met_artists.json")
    existing_artists = load(EXISTING_ARTISTS)

    prior = {w["artworkId"] for w in production + phase14 + phase14b + phase14c}
    ids = [w["artworkId"] for w in met]
    assert len(met) == 9
    assert len(ids) == len(set(ids))
    assert not (set(ids) & prior)
    assert all(w["sourceType"] == "met_museum" for w in met)
    assert all(w["isPublicDomain"] is True for w in met)
    assert all(w["license"] == "CC0" for w in met)
    assert all(w["artworkType"] == "painting" for w in met)
    assert all(w.get("artMovement") is None for w in met)
    assert all(
        w["imageUrl"].startswith("https://images.metmuseum.org/") for w in met
    )

    known_artists = {a["artistId"] for a in existing_artists + artists}
    for work in met:
        assert work["artistId"] in known_artists
        assert work.get("themes")
        assert work["sourceObjectId"]
        assert work["creditLine"]
        assert work["sourceUrl"].startswith(
            "https://www.metmuseum.org/art/collection/search/"
        )
        assert work["metadataSource"].startswith(
            "The Metropolitan Museum of Art Open Access API"
        )


def test_met_artist_records():
    artists = load(STAGING / "phase15_met_artists.json")
    assert len(artists) == 9
    for artist in artists:
        assert artist["sourceArtistId"] is not None
        assert artist["artistType"] in {"individual", "collective", "unknown"}
        assert artist["schemaVersion"] == 1


def test_combined_counts_and_painting_specific_themes():
    production = load(EXISTING)
    phase14 = load(STAGING / "phase14_artworks.json")
    phase14c = load(STAGING / "phase14c_artworks.json")
    met = load(STAGING / "phase15_met_artworks.json")
    combined = production + phase14 + phase14c + met

    assert len(combined) == 144
    assert sum(w["artworkType"] == "painting" for w in combined) == 62

    mythology = [w for w in combined if "mythology" in w.get("themes", [])]
    everyday = [w for w in combined if "everyday_life" in w.get("themes", [])]
    assert len(mythology) == 10
    assert sum(w["artworkType"] == "painting" for w in mythology) == 5
    assert len(everyday) == 9
    assert sum(w["artworkType"] == "painting" for w in everyday) == 5

from __future__ import annotations

import pytest

from app.domain.recommendation import Artwork, Preferences
from app.domain.scoring import ScoringWeights, recommend, score_artwork


def artwork(
    artwork_id: str,
    *,
    artist_id: str = "artist_a",
    artist: str = "Artist A",
    artwork_type: str = "painting",
    movement: str | None = "baroque",
    colors: tuple[str, ...] = ("warm",),
    themes: tuple[str, ...] = ("portrait",),
    period: str | None = "baroque",
) -> Artwork:
    return Artwork(
        artwork_id=artwork_id,
        title=f"Title {artwork_id}",
        artist=artist,
        artist_id=artist_id,
        artwork_type=artwork_type,
        art_movement=movement,
        colors=list(colors),
        themes=list(themes),
        historical_period=period,
    )


def preferences(
    *,
    movements: tuple[str, ...] = ("baroque",),
    artwork_types: tuple[str, ...] = ("painting",),
    colors: tuple[str, ...] = ("warm",),
    themes: tuple[str, ...] = ("portrait",),
    periods: tuple[str, ...] = ("baroque",),
) -> Preferences:
    return Preferences(
        movements=list(movements),
        artwork_types=list(artwork_types),
        colors=list(colors),
        themes=list(themes),
        periods=list(periods),
    )


def test_exact_match_scores_one_and_explains_actual_metadata() -> None:
    candidate = artwork("met_1")
    result = recommend(
        [candidate],
        preferences(),
        limit=10,
    )

    assert result.candidate_count == 1
    assert result.excluded_count == 0
    assert result.fallback_used is False
    item = result.items[0]
    assert item.artwork_id == "met_1"
    assert item.score == pytest.approx(1.0)
    assert item.matched_categories == [
        "movements",
        "artworkTypes",
        "colors",
        "themes",
        "periods",
    ]
    assert "movement: baroque" in item.explanation
    assert "color: warm" in item.explanation
    assert "theme: portrait" in item.explanation
    assert "period: baroque" in item.explanation
    assert item.fallback is False


def test_partial_match_is_normalized_by_active_weights() -> None:
    candidate = artwork("met_1")
    result = score_artwork(
        candidate,
        Preferences(movements=["baroque"], colors=["cool"]),
        weights=ScoringWeights(
            movements=0.5,
            artwork_types=0.0,
            colors=0.5,
            themes=0.0,
            periods=0.0,
        ),
    )

    assert result.score == pytest.approx(0.5)
    assert result.matched_categories == ("movements",)
    assert "color" not in result.explanation


def test_partial_array_match_uses_preference_coverage() -> None:
    result = score_artwork(
        artwork("met_1", colors=("warm",)),
        Preferences(colors=["warm", "cool"]),
    )

    assert result.score == pytest.approx(0.5)
    assert result.matched_categories == ("colors",)
    assert "color: warm" in result.explanation
    assert "cool" not in result.explanation


def test_multiple_category_matches_are_combined() -> None:
    candidate = artwork("met_1", colors=("warm", "cool"), themes=("portrait", "nature"))
    result = score_artwork(
        candidate,
        preferences(
            movements=("baroque",),
            artwork_types=("painting",),
            colors=("warm", "cool"),
            themes=("portrait", "nature"),
            periods=("baroque",),
        ),
    )

    assert result.score == pytest.approx(1.0)
    assert result.matched_categories == (
        "movements",
        "artworkTypes",
        "colors",
        "themes",
        "periods",
    )
    assert "color: warm, cool" in result.explanation


def test_excluded_types_are_removed_before_scoring() -> None:
    paintings = [artwork("met_paint", artist_id="artist_paint")]
    photos = [artwork("met_photo", artwork_type="photography", artist_id="artist_photo")]
    result = recommend(
        paintings + photos,
        Preferences(artwork_types=["painting"]),
        excluded_types=("painting",),
    )

    assert result.candidate_count == 1
    assert result.excluded_count == 1
    assert [item.artwork_id for item in result.items] == ["met_photo"]
    assert result.items[0].matched_categories == []


def test_missing_metadata_does_not_invent_a_match_or_hide_missing_dimensions() -> None:
    candidate = artwork(
        "met_1",
        movement=None,
        colors=(),
        themes=(),
        period=None,
    )
    result = score_artwork(candidate, preferences())

    # Only artworkType is available. Missing categories remain in the
    # denominator, so they cannot inflate the score to a perfect match.
    assert result.score == pytest.approx(0.25)
    assert result.matched_categories == ("artworkTypes",)
    assert "movement" not in result.explanation
    assert "color" not in result.explanation


def test_strong_multi_preference_match_outranks_type_only_work() -> None:
    type_only = artwork(
        "commons_type_only",
        artist_id="artist_a",
        movement=None,
        colors=(),
        themes=(),
        period=None,
    )
    strong_match = artwork(
        "met_strong",
        artist_id="artist_b",
        artwork_type="painting",
        movement=None,
        colors=(),
        themes=("nature", "landscape"),
        period=None,
    )
    result = recommend(
        [type_only, strong_match],
        Preferences(
            artwork_types=["painting"],
            themes=["nature", "landscape"],
        ),
        limit=2,
    )

    assert [item.artwork_id for item in result.items] == [
        "met_strong",
        "commons_type_only",
    ]
    assert result.items[0].score > result.items[1].score


def test_selected_artwork_type_ranks_before_other_media() -> None:
    painting = artwork(
        "met_painting",
        artwork_type="painting",
        movement=None,
        colors=(),
        themes=(),
        period=None,
    )
    sculpture = artwork("met_sculpture", artwork_type="sculpture")
    result = recommend(
        [sculpture, painting],
        Preferences(
            artwork_types=["painting"],
            movements=["baroque"],
            colors=["warm"],
            themes=["portrait"],
            periods=["baroque"],
        ),
        limit=2,
    )

    assert [item.artwork_id for item in result.items] == [
        "met_painting",
        "met_sculpture",
    ]


def test_liked_painting_portrait_does_not_boost_other_media() -> None:
    liked_painting = artwork("met_liked", artwork_type="painting")
    painting = artwork("met_painting", artwork_type="painting")
    photograph = artwork("met_photo", artwork_type="photography")
    printmaking = artwork("met_print", artwork_type="printmaking")
    prefs = Preferences(
        movements=["baroque"],
        artwork_types=["painting"],
        themes=["portrait"],
    )

    painting_score = score_artwork(
        painting,
        prefs,
        liked_artworks=[liked_painting],
    )
    photo_score = score_artwork(
        photograph,
        prefs,
        liked_artworks=[liked_painting],
    )
    print_score = score_artwork(
        printmaking,
        prefs,
        liked_artworks=[liked_painting],
    )

    assert painting_score.liked_similarity > 0
    assert photo_score.liked_similarity == 0
    assert print_score.liked_similarity == 0
    assert photo_score.score == print_score.score


def test_liked_work_is_secondary_to_explicit_preferences() -> None:
    liked_painting = artwork("met_liked", artwork_type="painting")
    mismatched_painting = artwork(
        "met_mismatch",
        artwork_type="painting",
        movement="cubism",
        themes=("portrait",),
    )
    result = score_artwork(
        mismatched_painting,
        Preferences(movements=["baroque"]),
        liked_artworks=[liked_painting],
    )

    # The shared type/theme alone cannot turn an explicit-preference miss
    # into a positive recommendation.
    assert result.score == 0.0
    assert result.liked_similarity > 0


def test_partial_positive_selection_falls_back_without_attribute_error() -> None:
    candidates = [
        artwork("met_positive", movement="baroque"),
        artwork("met_zero", movement="cubism"),
    ]
    result = recommend(
        candidates,
        Preferences(movements=["baroque"]),
        limit=2,
    )

    assert [item.artwork_id for item in result.items] == [
        "met_positive",
        "met_zero",
    ]
    assert result.fallback_used is True


def test_empty_preferences_use_diverse_fallback_without_matches() -> None:
    candidates = [
        artwork("met_1", artist_id="artist_a"),
        artwork("met_2", artist_id="artist_b"),
        artwork("met_3", artist_id="artist_c"),
    ]
    result = recommend(candidates, Preferences(), limit=3)

    assert result.fallback_used is True
    assert len(result.items) == 3
    assert {item.artwork_id for item in result.items} == {
        "met_1",
        "met_2",
        "met_3",
    }
    assert all(item.score == 0.0 for item in result.items)
    assert all(item.matched_categories == [] for item in result.items)
    assert all("No preferences selected" in item.explanation for item in result.items)


def test_one_category_preference_still_scores() -> None:
    candidate = artwork("met_1", artwork_type="photography")
    result = score_artwork(
        candidate,
        Preferences(artwork_types=["photography"]),
    )

    assert result.score == pytest.approx(1.0)
    assert result.matched_categories == ("artworkTypes",)
    assert "type: photography" in result.explanation


def test_no_matching_candidates_fall_back_without_fabricated_reasons() -> None:
    candidate = artwork("met_1", movement="baroque")
    result = recommend(
        [candidate],
        Preferences(movements=["cubism"], colors=["dark"]),
    )

    assert result.fallback_used is True
    assert result.items[0].score == 0.0
    assert result.items[0].matched_categories == []
    assert "Matches" not in result.items[0].explanation
    assert "No selected preference metadata matched" in result.items[0].explanation


def test_empty_after_exclusions_returns_empty_response() -> None:
    candidate = artwork("met_1")
    result = recommend(
        [candidate],
        preferences(),
        excluded_types=("painting",),
    )

    assert result.items == []
    assert result.candidate_count == 0
    assert result.excluded_count == 1
    assert result.fallback_used is False


def test_ordering_is_deterministic_and_duplicate_free() -> None:
    candidates = [
        artwork("met_c", artist_id="artist_c"),
        artwork("met_a", artist_id="artist_a"),
        artwork("met_b", artist_id="artist_b"),
        artwork("met_a", artist_id="artist_duplicate"),
    ]
    first = recommend(candidates, Preferences(), limit=10)
    second = recommend(candidates, Preferences(), limit=10)

    assert [item.artwork_id for item in first.items] == [
        "met_a",
        "met_b",
        "met_c",
    ]
    assert [item.artwork_id for item in first.items] == [
        item.artwork_id for item in second.items
    ]
    assert len({item.artwork_id for item in first.items}) == len(first.items)


def test_artist_diversity_cap_prefers_alternatives() -> None:
    candidates = [
        artwork(f"met_same_{index}", artist_id="artist_same")
        for index in range(5)
    ] + [
        artwork(f"met_other_{index}", artist_id=f"artist_other_{index}")
        for index in range(5)
    ]
    result = recommend(candidates, Preferences(), limit=6)

    same_artist_count = sum(
        1
        for item in result.items
        if item.artwork_id.startswith("met_same_")
    )
    assert same_artist_count <= 2
    assert len(result.items) == 6


def test_custom_weights_are_configurable() -> None:
    candidate = artwork("met_1")
    result = score_artwork(
        candidate,
        Preferences(movements=["baroque"], themes=["nature"]),
        weights=ScoringWeights(
            movements=1.0,
            artwork_types=0.0,
            colors=0.0,
            themes=0.0,
            periods=0.0,
        ),
    )

    assert result.score == pytest.approx(1.0)
    assert result.matched_categories == ("movements",)


def test_invalid_weights_are_rejected() -> None:
    with pytest.raises(ValueError):
        ScoringWeights(movements=-0.1)
    with pytest.raises(ValueError):
        ScoringWeights(
            movements=0,
            artwork_types=0,
            colors=0,
            themes=0,
            periods=0,
        )

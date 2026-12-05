import 'package:arttaste/features/catalog/domain/artwork.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:arttaste/features/recommendations/domain/discovery_feed.dart';
import 'package:arttaste/features/recommendations/domain/recommendation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/catalog_fixtures.dart';

void main() {
  const preferences = UserPreferences(
    movements: ['impressionism'],
    artworkTypes: ['painting'],
    colors: ['warm'],
    themes: ['nature'],
    periods: [],
    version: 1,
  );

  DiscoverySection hiddenSection(DiscoveryFeed feed) {
    return feed.sections.firstWhere((section) => section.id == 'hidden_gems');
  }

  test('selects relevant underrepresented works and excludes For You duplicates',
      () {
    final catalog = [
      sampleArtwork(
        artworkId: 'met_for_you',
        artistId: 'artist_familiar',
        artMovement: 'impressionism',
        themes: const ['nature'],
      ),
      sampleArtwork(
        artworkId: 'met_rare_1',
        artistId: 'artist_rare_1',
        artMovement: 'impressionism',
        themes: const ['nature'],
      ),
      sampleArtwork(
        artworkId: 'met_rare_2',
        artistId: 'artist_rare_2',
        artMovement: 'impressionism',
        themes: const ['nature'],
      ),
      sampleArtwork(
        artworkId: 'met_rare_3',
        artistId: 'artist_rare_3',
        artMovement: 'impressionism',
        themes: const [],
      ),
      sampleArtwork(
        artworkId: 'met_irrelevant',
        artistId: 'artist_other',
        artMovement: 'baroque',
        artworkType: 'sculpture',
        colors: const ['cool'],
        themes: const ['portrait'],
      ),
      sampleArtwork(
        artworkId: 'met_disliked',
        artistId: 'artist_disliked',
        artMovement: 'impressionism',
        themes: const ['nature'],
      ),
    ];

    final feed = buildDiscoveryFeed(
      catalog: catalog,
      recommendations: const [
        Recommendation(
          artworkId: 'met_for_you',
          score: 1,
          matchedCategories: ['movements'],
          explanation: 'For You match',
          fallback: false,
        ),
      ],
      preferences: preferences,
      dislikedIds: const {'met_disliked'},
      hiddenIds: const {},
    );

    final hidden = hiddenSection(feed);
    final ids = hidden.items.map((item) => item.artwork.artworkId).toList();

    expect(ids, isNot(contains('met_for_you')));
    expect(ids, isNot(contains('met_irrelevant')));
    expect(ids, isNot(contains('met_disliked')));
    expect(ids, containsAll(['met_rare_1', 'met_rare_2']));
    expect(ids.toSet().length, ids.length);
    expect(
      hidden.items.every(
        (item) => item.explanation.contains('Underrepresented Artist'),
      ),
      isTrue,
    );
  });

  test('caps one hidden gem per artist', () {
    final catalog = [
      for (var index = 1; index <= 2; index++)
        sampleArtwork(
          artworkId: 'met_artist_$index',
          artistId: 'artist_shared',
          artMovement: 'impressionism',
          themes: const [],
        ),
    ];

    final feed = buildDiscoveryFeed(
      catalog: catalog,
      recommendations: const [],
      preferences: preferences,
      dislikedIds: const {},
      hiddenIds: const {},
    );

    final hidden = hiddenSection(feed);
    expect(hidden.items.length, 1);
    expect(hidden.items.single.artwork.artistId, 'artist_shared');
  });

  test('caps movement diversity and does not duplicate artwork IDs', () {
    final catalog = [
      for (var index = 1; index <= 4; index++)
        sampleArtwork(
          artworkId: 'met_$index',
          artistId: 'artist_$index',
          artMovement: 'impressionism',
          themes: const [],
        ),
    ];

    final feed = buildDiscoveryFeed(
      catalog: catalog,
      recommendations: const [],
      preferences: preferences,
      dislikedIds: const {},
      hiddenIds: const {},
    );

    final hidden = hiddenSection(feed);
    expect(hidden.items.length, lessThanOrEqualTo(2));
    expect(
      hidden.items.map((item) => item.artwork.artworkId).toSet().length,
      hidden.items.length,
    );
  });

  test('excludes a metadata-incomplete work with no rare criterion', () {
    final incomplete = sampleArtwork(
      artworkId: 'met_incomplete',
      artistId: 'artist_common',
      artMovement: null,
      artworkType: 'painting',
      colors: const [],
      themes: const [],
      sourceType: null,
    );
    final commonWorks = [
      for (var index = 1; index <= 3; index++)
        sampleArtwork(
          artworkId: 'met_common_$index',
          artistId: 'artist_common',
          artMovement: 'impressionism',
          themes: const [],
          colors: const [],
        ),
      incomplete,
    ];

    final feed = buildDiscoveryFeed(
      catalog: commonWorks,
      recommendations: const [],
      preferences: preferences,
      dislikedIds: const {},
      hiddenIds: const {},
    );

    expect(
      hiddenSection(feed)
          .items
          .map((item) => item.artwork.artworkId)
          .contains('met_incomplete'),
      isFalse,
    );
  });

  test('provides an empty state when no meaningful candidates exist', () {
    final feed = buildDiscoveryFeed(
      catalog: [
        sampleArtwork(
          artworkId: 'met_only',
          artistId: 'artist_only',
          artMovement: 'baroque',
          artworkType: 'sculpture',
          colors: const ['cool'],
          themes: const ['portrait'],
        ),
      ],
      recommendations: const [],
      preferences: preferences,
      dislikedIds: const {},
      hiddenIds: const {},
    );

    final hidden = hiddenSection(feed);
    expect(hidden.items, isEmpty);
    expect(hidden.emptyMessage, isNotNull);
  });

  test('insufficient catalog still builds without exceptions', () {
    final feed = buildDiscoveryFeed(
      catalog: const <Artwork>[],
      recommendations: const [],
      preferences: preferences,
      dislikedIds: const {},
      hiddenIds: const {},
    );

    expect(feed.sections, isEmpty);
  });
}

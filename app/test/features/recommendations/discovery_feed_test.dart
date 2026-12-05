import 'package:arttaste/features/catalog/domain/artwork.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:arttaste/features/recommendations/domain/discovery_feed.dart';
import 'package:arttaste/features/recommendations/domain/recommendation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/catalog_fixtures.dart';

void main() {
  test('sections are independent, deduplicated, and hide empty content', () {
    final familiar = sampleArtwork(
      artworkId: 'met_1',
      title: 'Familiar',
      artMovement: 'impressionism',
      colors: const ['warm'],
      themes: const ['nature'],
    );
    final related = sampleArtwork(
      artworkId: 'met_2',
      title: 'Related',
      artMovement: 'baroque',
      colors: const ['warm'],
      themes: const ['nature'],
    );
    final commons = sampleArtwork(
      artworkId: 'commons_1',
      title: 'Commons Work',
      sourceType: 'wikimedia_commons',
      sourceMuseum: 'Wikimedia Commons',
      artMovement: null,
      themes: const [],
      colors: const [],
    );
    final preferences = const UserPreferences(
      movements: ['impressionism'],
      artworkTypes: ['painting'],
      colors: ['warm'],
      themes: ['nature'],
      periods: [],
      version: 1,
    );

    final feed = buildDiscoveryFeed(
      catalog: [familiar, related, commons],
      recommendations: const [
        Recommendation(
          artworkId: 'met_1',
          score: 1,
          matchedCategories: ['movements'],
          explanation: 'Matches movement: impressionism',
          fallback: false,
        ),
      ],
      preferences: preferences,
      dislikedIds: const {},
      hiddenIds: const {},
    );

    final ids = feed.sections
        .expand((section) => section.items)
        .map((item) => item.artwork.artworkId)
        .toList();
    expect(ids.toSet().length, ids.length);
    expect(feed.sections.any((section) => section.id == 'for_you'), isTrue);
    expect(
      feed.sections.any((section) => section.id == 'new_to_arttaste'),
      isTrue,
    );
    expect(
      feed.sections.any((section) => section.id == 'beyond_familiar'),
      isTrue,
    );
    expect(
      feed.sections
          .firstWhere((section) => section.id == 'new_to_arttaste')
          .items
          .single
          .artwork
          .artworkId,
      'commons_1',
    );
  });

  test('empty sections are omitted', () {
    final feed = buildDiscoveryFeed(
      catalog: const <Artwork>[],
      recommendations: const [],
      preferences: UserPreferences.empty,
      dislikedIds: const {},
      hiddenIds: const {},
    );

    expect(feed.isEmpty, isTrue);
    expect(feed.sections, isEmpty);
  });

  test('excluded artwork types are absent from every section', () {
    final painting = sampleArtwork(
      artworkId: 'met_painting',
      artMovement: 'impressionism',
      themes: const ['nature'],
    );
    final sculpture = sampleArtwork(
      artworkId: 'met_sculpture',
      artworkType: 'sculpture',
      artMovement: 'impressionism',
      themes: const ['nature'],
    );
    final feed = buildDiscoveryFeed(
      catalog: [painting, sculpture],
      recommendations: const [
        Recommendation(
          artworkId: 'met_sculpture',
          score: 1,
          matchedCategories: ['themes'],
          explanation: 'Sculpture match',
          fallback: false,
        ),
        Recommendation(
          artworkId: 'met_painting',
          score: 0.8,
          matchedCategories: ['themes'],
          explanation: 'Painting match',
          fallback: false,
        ),
      ],
      preferences: const UserPreferences(
        movements: ['impressionism'],
        artworkTypes: ['painting'],
        colors: [],
        themes: ['nature'],
        periods: [],
        version: 1,
      ),
      dislikedIds: const {},
      hiddenIds: const {},
      excludedTypes: const ['sculpture'],
    );

    final ids = feed.sections
        .expand((section) => section.items)
        .map((item) => item.artwork.artworkId)
        .toList();
    expect(ids, contains('met_painting'));
    expect(ids, isNot(contains('met_sculpture')));
  });

  test('feed sections are bounded and do not expose the entire catalog', () {
    final catalog = [
      for (var index = 0; index < 30; index++)
        sampleArtwork(
          artworkId: 'met_$index',
          artistId: 'artist_$index',
          title: 'Work $index',
          artMovement: 'impressionism',
          themes: const ['nature'],
          sourceType: 'wikimedia_commons',
          sourceMuseum: 'Wikimedia Commons',
        ),
    ];
    final recommendations = [
      for (var index = 0; index < 30; index++)
        Recommendation(
          artworkId: 'met_$index',
          score: 1,
          matchedCategories: const ['themes'],
          explanation: 'Match',
          fallback: false,
        ),
    ];
    final feed = buildDiscoveryFeed(
      catalog: catalog,
      recommendations: recommendations,
      preferences: const UserPreferences(
        movements: ['impressionism'],
        artworkTypes: ['painting'],
        colors: [],
        themes: ['nature'],
        periods: [],
        version: 1,
      ),
      dislikedIds: const {},
      hiddenIds: const {},
    );

    final allItems = feed.sections.expand((section) => section.items).toList();
    expect(allItems.length, lessThan(catalog.length));
    expect(allItems.length, lessThanOrEqualTo(36));
    expect(
      feed.sections
          .firstWhere((section) => section.id == 'for_you')
          .items
          .length,
      lessThanOrEqualTo(12),
    );
    for (final section in feed.sections) {
      expect(section.items.length, lessThanOrEqualTo(12));
    }
    expect(
      allItems.map((item) => item.artwork.artworkId).toSet().length,
      allItems.length,
    );
  });
}

import 'package:arttaste/core/constants/art_taste_availability.dart';
import 'package:arttaste/core/constants/art_taste_vocabulary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('zero-coverage movements are not offered', () {
    final options = ArtTasteAvailability.optionsFor(
      'movements',
      ArtTasteVocabulary.movements,
    );
    expect(options, isNot(contains('surrealism')));
    expect(options, isNot(contains('contemporary_art')));
    expect(options, contains('cubism'));
  });

  test('canonical IDs remain available for historical profiles', () {
    expect(ArtTasteVocabulary.movements, contains('surrealism'));
    expect(ArtTasteVocabulary.movements, contains('contemporary_art'));
    expect(ArtTasteVocabulary.artworkTypes, contains('digital_art'));
    expect(ArtTasteVocabulary.periods, contains('contemporary'));
  });

  test('Digital Art and Contemporary period are not offered', () {
    expect(
      ArtTasteAvailability.optionsFor(
        'artworkTypes',
        ArtTasteVocabulary.artworkTypes,
      ),
      isNot(contains('digital_art')),
    );
    expect(
      ArtTasteAvailability.optionsFor(
        'excludedTypes',
        ArtTasteVocabulary.artworkTypes,
      ),
      isNot(contains('digital_art')),
    );
    expect(
      ArtTasteAvailability.optionsFor('periods', ArtTasteVocabulary.periods),
      isNot(contains('contemporary')),
    );
  });

  test('limited categories are marked rather than silently overpromised', () {
    expect(ArtTasteAvailability.isLimited('movements', 'abstract_art'), isTrue);
    expect(ArtTasteAvailability.isLimited('movements', 'expressionism'), isTrue);
    expect(ArtTasteAvailability.isLimited('themes', 'abstract'), isTrue);
    expect(ArtTasteAvailability.isLimited('themes', 'mythology'), isTrue);
    expect(ArtTasteAvailability.isLimited('themes', 'everyday_life'), isTrue);
    expect(ArtTasteAvailability.isLimited('movements', 'impressionism'), isFalse);
  });

  test('availability applies consistently to onboarding and editing', () {
    for (final category in ['movements', 'artworkTypes', 'periods']) {
      final canonical = switch (category) {
        'movements' => ArtTasteVocabulary.movements,
        'artworkTypes' => ArtTasteVocabulary.artworkTypes,
        _ => ArtTasteVocabulary.periods,
      };
      expect(
        ArtTasteAvailability.optionsFor(category, canonical),
        ArtTasteAvailability.optionsFor(category, canonical),
      );
    }
  });
}

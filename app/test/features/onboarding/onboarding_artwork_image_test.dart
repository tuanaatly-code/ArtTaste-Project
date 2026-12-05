import 'package:arttaste/core/constants/art_taste_vocabulary.dart';
import 'package:arttaste/features/onboarding/domain/onboarding_artwork_image.dart';
import 'package:arttaste/features/onboarding/domain/onboarding_step.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/catalog_fixtures.dart';

void main() {
  test('every image-bearing onboarding option resolves an actual image', () {
    final cases = <(OnboardingCategory, String)>[
      for (final option in ArtTasteVocabulary.movements)
        (OnboardingCategory.movements, option),
      for (final option in ArtTasteVocabulary.artworkTypes) ...[
        (OnboardingCategory.artworkTypes, option),
        (OnboardingCategory.excludedTypes, option),
      ],
      for (final option in ArtTasteVocabulary.themes)
        (OnboardingCategory.themes, option),
      for (final option in ArtTasteVocabulary.periods)
        (OnboardingCategory.periods, option),
    ];

    for (final (category, option) in cases) {
      final artwork = sampleArtwork(
        artworkId: 'test_$option',
        artworkType:
            category == OnboardingCategory.artworkTypes ||
                category == OnboardingCategory.excludedTypes
            ? option
            : 'painting',
        artMovement: option,
        themes: [option],
        historicalPeriod: option,
        imageUrl: 'https://images.example/$option.jpg',
      );
      final image = resolveOnboardingArtworkImage(
        category: category,
        option: option,
        catalog: [artwork],
      );

      expect(
        image.hasImage,
        isTrue,
        reason: 'No image resolved for ${category.name}/$option',
      );
      expect(
        image.imageUrl ?? image.assetPath,
        isNotNull,
        reason: 'Empty visual source for ${category.name}/$option',
      );
    }
  });

  test('missing catalog metadata falls back instead of inventing an image', () {
    final image = resolveOnboardingArtworkImage(
      category: OnboardingCategory.themes,
      option: 'mythology',
      catalog: [
        sampleArtwork(
          themes: ['portrait'],
          imageUrl: 'https://images.example/portrait.jpg',
        ),
      ],
    );

    expect(image.hasImage, isFalse);
  });

  test('digital art and contemporary use explicit bundled examples', () {
    final digital = resolveOnboardingArtworkImage(
      category: OnboardingCategory.excludedTypes,
      option: 'digital_art',
      catalog: const [],
    );
    final contemporary = resolveOnboardingArtworkImage(
      category: OnboardingCategory.periods,
      option: 'contemporary',
      catalog: const [],
    );

    expect(digital.assetPath, 'assets/sponsored/the_wound.png');
    expect(contemporary.assetPath, 'assets/onboarding/contemporary.jpg');
  });
}

import '../../catalog/domain/artwork.dart';
import 'onboarding_step.dart';

/// One visual example for an onboarding option.
///
/// Catalog images are preferred for movements, types, themes, periods and
/// excluded types. A small number of categories have no matching catalog
/// metadata (for example digital art), so bundled representative assets are
/// used only as explicit fallbacks.
class OnboardingArtworkImage {
  const OnboardingArtworkImage({this.imageUrl, this.assetPath});

  final String? imageUrl;
  final String? assetPath;

  bool get hasImage =>
      (imageUrl?.trim().isNotEmpty ?? false) ||
      (assetPath?.trim().isNotEmpty ?? false);
}

const _movementAssets = <String, String>{
  'cubism': 'assets/onboarding/cubism.jpg',
  'abstract_art': 'assets/onboarding/abstract.jpg',
  'surrealism': 'assets/onboarding/surrealism.jpg',
  'contemporary_art': 'assets/onboarding/contemporary.jpg',
};

const _periodAssets = <String, String>{
  'contemporary': 'assets/onboarding/contemporary.jpg',
};

const _typeAssets = <String, String>{
  'digital_art': 'assets/sponsored/the_wound.png',
};

OnboardingArtworkImage resolveOnboardingArtworkImage({
  required OnboardingCategory category,
  required String option,
  required List<Artwork> catalog,
}) {
  final asset = switch (category) {
    OnboardingCategory.movements => _movementAssets[option],
    OnboardingCategory.periods => _periodAssets[option],
    OnboardingCategory.artworkTypes ||
    OnboardingCategory.excludedTypes => _typeAssets[option],
    OnboardingCategory.colors || OnboardingCategory.themes => null,
  };
  if (asset != null) return OnboardingArtworkImage(assetPath: asset);

  Artwork? match;
  for (final artwork in catalog) {
    if (!_matches(category, option, artwork)) continue;
    if (artwork.imageUrl == null || artwork.imageUrl!.trim().isEmpty) continue;
    match = artwork;
    break;
  }
  return OnboardingArtworkImage(imageUrl: match?.imageUrl);
}

bool _matches(OnboardingCategory category, String option, Artwork artwork) {
  return switch (category) {
    OnboardingCategory.movements => artwork.artMovement == option,
    OnboardingCategory.artworkTypes ||
    OnboardingCategory.excludedTypes => artwork.artworkType == option,
    OnboardingCategory.themes => artwork.themes.contains(option),
    OnboardingCategory.periods => artwork.historicalPeriod == option,
    OnboardingCategory.colors => false,
  };
}

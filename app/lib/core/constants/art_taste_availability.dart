/// Catalog-backed availability for selectable onboarding/profile options.
///
/// Canonical IDs stay in [ArtTasteVocabulary] for historical profile data and
/// backend compatibility. Hiding an option here only changes what is offered
/// for new selections; it does not remap or delete existing preferences.
abstract final class ArtTasteAvailability {
  static const hiddenMovements = {'surrealism', 'contemporary_art'};
  static const limitedMovements = {'abstract_art', 'expressionism'};
  static const hiddenArtworkTypes = {'digital_art'};
  static const hiddenPeriods = {'contemporary'};
  static const limitedThemes = {'abstract', 'mythology', 'everyday_life'};

  static List<String> optionsFor(String category, List<String> options) {
    final hidden = switch (category) {
      'movements' => hiddenMovements,
      'artworkTypes' || 'excludedTypes' => hiddenArtworkTypes,
      'periods' => hiddenPeriods,
      _ => const <String>{},
    };
    return options.where((option) => !hidden.contains(option)).toList();
  }

  static bool isLimited(String category, String option) {
    return switch (category) {
      'movements' => limitedMovements.contains(option),
      'themes' => limitedThemes.contains(option),
      _ => false,
    };
  }

  static bool hasLimitedOptions(String category, List<String> options) {
    return optionsFor(category, options).any(
      (option) => isLimited(category, option),
    );
  }
}

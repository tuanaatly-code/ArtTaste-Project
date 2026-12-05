import '../../../core/constants/art_taste_vocabulary.dart';

enum OnboardingCategory {
  movements,
  artworkTypes,
  colors,
  themes,
  periods,
  excludedTypes,
}

class OnboardingStep {
  const OnboardingStep({
    required this.category,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.options,
  });

  final OnboardingCategory category;
  final String eyebrow;
  final String title;
  final String description;
  final List<String> options;
}

abstract final class OnboardingSteps {
  static const all = [
    OnboardingStep(
      category: OnboardingCategory.movements,
      eyebrow: 'Your eye',
      title: 'What movements move you?',
      description:
          'A few choices help ArtTaste understand what catches your eye. '
          'Select any movements you are drawn to.',
      options: ArtTasteVocabulary.movements,
    ),
    OnboardingStep(
      category: OnboardingCategory.artworkTypes,
      eyebrow: 'Medium',
      title: 'What kinds of art?',
      description:
          'Painting, photography, sculpture — choose the forms you want '
          'to see more of.',
      options: ArtTasteVocabulary.artworkTypes,
    ),
    OnboardingStep(
      category: OnboardingCategory.colors,
      eyebrow: 'Palette',
      title: 'Which palettes pull you in?',
      description:
          'Think about the colors and moods you return to. Select any that '
          'feel like you.',
      options: ArtTasteVocabulary.colors,
    ),
    OnboardingStep(
      category: OnboardingCategory.themes,
      eyebrow: 'Subject',
      title: 'What themes stay with you?',
      description:
          'Choose the subjects and ideas you would like your collection '
          'to explore.',
      options: ArtTasteVocabulary.themes,
    ),
    OnboardingStep(
      category: OnboardingCategory.periods,
      eyebrow: 'Time',
      title: 'Which eras interest you?',
      description:
          'Select the periods you want to see represented in your '
          'recommendations.',
      options: ArtTasteVocabulary.periods,
    ),
    OnboardingStep(
      category: OnboardingCategory.excludedTypes,
      eyebrow: 'Edit',
      title: 'Anything to leave out?',
      description:
          'Choose any artwork types you would rather not see. You can '
          'finish without selecting anything.',
      options: ArtTasteVocabulary.artworkTypes,
    ),
  ];
}

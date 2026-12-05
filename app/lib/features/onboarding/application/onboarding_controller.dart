import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/profile_failure.dart';
import '../../auth/application/auth_providers.dart';
import '../../profile/application/user_profile_providers.dart';
import '../../profile/domain/user_profile.dart';
import '../domain/onboarding_step.dart';
import '../../../core/constants/art_taste_vocabulary.dart';

class OnboardingState {
  const OnboardingState({
    this.stepIndex = 0,
    this.movements = const <String>{},
    this.artworkTypes = const <String>{},
    this.colors = const <String>{},
    this.themes = const <String>{},
    this.periods = const <String>{},
    this.excludedTypes = const <String>{},
    this.isSaving = false,
    this.errorMessage,
  });

  final int stepIndex;
  final Set<String> movements;
  final Set<String> artworkTypes;
  final Set<String> colors;
  final Set<String> themes;
  final Set<String> periods;
  final Set<String> excludedTypes;
  final bool isSaving;
  final String? errorMessage;

  OnboardingStep get currentStep => OnboardingSteps.all[stepIndex];

  bool get isFirstStep => stepIndex == 0;
  bool get isLastStep => stepIndex == OnboardingSteps.all.length - 1;
  int get selectedCount => _selectionFor(currentStep.category).length;

  Set<String> _selectionFor(OnboardingCategory category) {
    return switch (category) {
      OnboardingCategory.movements => movements,
      OnboardingCategory.artworkTypes => artworkTypes,
      OnboardingCategory.colors => colors,
      OnboardingCategory.themes => themes,
      OnboardingCategory.periods => periods,
      OnboardingCategory.excludedTypes => excludedTypes,
    };
  }

  OnboardingState copyWith({
    int? stepIndex,
    Set<String>? movements,
    Set<String>? artworkTypes,
    Set<String>? colors,
    Set<String>? themes,
    Set<String>? periods,
    Set<String>? excludedTypes,
    bool? isSaving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OnboardingState(
      stepIndex: stepIndex ?? this.stepIndex,
      movements: movements ?? this.movements,
      artworkTypes: artworkTypes ?? this.artworkTypes,
      colors: colors ?? this.colors,
      themes: themes ?? this.themes,
      periods: periods ?? this.periods,
      excludedTypes: excludedTypes ?? this.excludedTypes,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class OnboardingController extends Notifier<OnboardingState> {
  @override
  OnboardingState build() => const OnboardingState();

  void toggle(String value) {
    final category = state.currentStep.category;
    final next = Set<String>.from(state._selectionFor(category));
    if (!next.add(value)) {
      next.remove(value);
    }

    state = switch (category) {
      OnboardingCategory.movements => state.copyWith(movements: next),
      OnboardingCategory.artworkTypes => state.copyWith(artworkTypes: next),
      OnboardingCategory.colors => state.copyWith(colors: next),
      OnboardingCategory.themes => state.copyWith(themes: next),
      OnboardingCategory.periods => state.copyWith(periods: next),
      OnboardingCategory.excludedTypes => state.copyWith(excludedTypes: next),
    };
  }

  void next() {
    if (state.isLastStep) {
      return;
    }
    state = state.copyWith(stepIndex: state.stepIndex + 1, clearError: true);
  }

  void back() {
    if (state.isFirstStep) {
      return;
    }
    state = state.copyWith(stepIndex: state.stepIndex - 1, clearError: true);
  }

  Future<void> complete() async {
    if (state.isSaving) {
      return;
    }

    state = state.copyWith(isSaving: true, clearError: true);

    try {
      final user = ref.read(authStateProvider).value;
      if (user == null) {
        throw const ProfileFailure('You need to be signed in to continue.');
      }

      await ref
          .read(userProfileRepositoryProvider)
          .completeOnboarding(
            uid: user.uid,
            preferences: UserPreferences(
              movements: _ordered(
                ArtTasteVocabulary.movements,
                state.movements,
              ),
              artworkTypes: _ordered(
                ArtTasteVocabulary.artworkTypes,
                state.artworkTypes,
              ),
              colors: _ordered(ArtTasteVocabulary.colors, state.colors),
              themes: _ordered(ArtTasteVocabulary.themes, state.themes),
              periods: _ordered(ArtTasteVocabulary.periods, state.periods),
              version: ArtTasteVocabulary.preferencesVersion,
            ),
            excludedTypes: _ordered(
              ArtTasteVocabulary.artworkTypes,
              state.excludedTypes,
            ),
          );

      state = state.copyWith(isSaving: false);
    } on ProfileFailure catch (error) {
      state = state.copyWith(isSaving: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Your preferences could not be saved. Please try again.',
      );
    }
  }

  List<String> _ordered(List<String> canonical, Set<String> selected) {
    return canonical.where(selected.contains).toList();
  }
}

final onboardingControllerProvider =
    NotifierProvider<OnboardingController, OnboardingState>(
      OnboardingController.new,
    );

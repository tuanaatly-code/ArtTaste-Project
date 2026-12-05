import 'package:arttaste/app/theme.dart';
import 'package:arttaste/features/profile/domain/profile_design.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:arttaste/features/profile/presentation/profile_appearance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('defaults are minimal and warm', () {
    expect(ProfileDesign.defaults.templateId, ProfileTemplates.minimalGallery);
    expect(ProfileDesign.defaults.accentId, ProfileAccents.warm);
    expect(ProfileDesign.defaults.featuredArtworkIds, isEmpty);
    expect(ProfileDesign.defaults.isDefault, isTrue);
  });

  test('fromMap falls back safely for unknown or missing values', () {
    final design = ProfileDesign.fromMap({
      'templateId': 'unknown',
      'accentId': 'neon',
      'featuredArtworkIds': ['met_1'],
    });

    expect(design.templateId, ProfileTemplates.minimalGallery);
    expect(design.accentId, ProfileAccents.warm);
    expect(design.featuredArtworkIds, ['met_1']);
  });

  test('fromMap caps and de-duplicates featured works', () {
    final design = ProfileDesign.fromMap({
      'templateId': ProfileTemplates.modernCurator,
      'accentId': ProfileAccents.dark,
      'featuredArtworkIds': const ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'a'],
    });

    expect(design.featuredArtworkIds.length, maxFeaturedArtworks);
    expect(
      design.featuredArtworkIds.toSet().length,
      design.featuredArtworkIds.length,
    );
  });

  test('all templates have distinct labels and descriptions', () {
    expect(
      ProfileTemplates.all.map(ProfileTemplates.label).toSet().length,
      ProfileTemplates.all.length,
    );
    expect(
      ProfileTemplates.all.map(ProfileTemplates.description).toSet().length,
      ProfileTemplates.all.length,
    );
  });

  test('UserProfile reads the optional design and defaults when absent', () {
    final withDesign = UserProfile.fromMap({
      'uid': 'ada',
      'email': 'ada@example.com',
      'preferences': UserPreferences.empty.toMap(),
      'excludedTypes': const [],
      'schemaVersion': 1,
      'onboardingCompleted': true,
      'profileDesign': {
        'templateId': ProfileTemplates.vintageMuseum,
        'accentId': ProfileAccents.pastel,
        'featuredArtworkIds': ['met_1'],
      },
    });
    expect(withDesign.design.templateId, ProfileTemplates.vintageMuseum);
    expect(withDesign.design.accentId, ProfileAccents.pastel);

    final withoutDesign = UserProfile.fromMap({
      'uid': 'ada',
      'email': 'ada@example.com',
      'preferences': UserPreferences.empty.toMap(),
      'excludedTypes': const [],
      'schemaVersion': 1,
      'onboardingCompleted': true,
    });
    expect(withoutDesign.design, ProfileDesign.defaults);
  });

  test('copyWith preserves the rest of the design', () {
    const design = ProfileDesign(
      templateId: ProfileTemplates.artJournal,
      accentId: ProfileAccents.cool,
      featuredArtworkIds: ['met_1'],
    );
    final changed = design.copyWith(accentId: ProfileAccents.dark);

    expect(changed.templateId, ProfileTemplates.artJournal);
    expect(changed.accentId, ProfileAccents.dark);
    expect(changed.featuredArtworkIds, ['met_1']);
  });

  test('every palette visibly changes every template background', () {
    for (final template in ProfileTemplates.all) {
      final backgrounds = {
        for (final accent in ProfileAccents.all)
          profileBackgroundColor(template, accent),
      };
      expect(
        backgrounds.length,
        ProfileAccents.all.length,
        reason: '$template must respond to all palette choices',
      );
    }
  });

  test('every palette has readable foreground colors on light and accent', () {
    for (final accent in ProfileAccents.all) {
      final onLight = profileAccentOnLight(accent);
      expect(
        _contrast(onLight, ArtTasteColors.paper),
        greaterThanOrEqualTo(4.5),
        reason: '$accent on light',
      );

      final onDark = profileAccentOnDark(accent);
      expect(
        _contrast(onDark, ArtTasteColors.ink),
        greaterThanOrEqualTo(3),
        reason: '$accent on dark',
      );

      final onAccent = profileOnAccent(accent);
      expect(
        _contrast(onAccent, profileAccentSurface(accent)),
        greaterThanOrEqualTo(4.5),
        reason: '$accent filled surface',
      );
    }
  });
}

double _contrast(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance > secondLuminance
      ? secondLuminance
      : firstLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

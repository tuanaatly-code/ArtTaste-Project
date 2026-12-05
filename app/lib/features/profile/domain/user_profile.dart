import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/art_taste_vocabulary.dart';
import 'profile_design.dart';

class UserPreferences {
  const UserPreferences({
    required this.movements,
    required this.artworkTypes,
    required this.colors,
    required this.themes,
    required this.periods,
    required this.version,
  });

  static const empty = UserPreferences(
    movements: [],
    artworkTypes: [],
    colors: [],
    themes: [],
    periods: [],
    version: ArtTasteVocabulary.preferencesVersion,
  );

  factory UserPreferences.fromMap(Map<String, Object?>? data) {
    List<String> readList(String key) {
      final value = data?[key];
      return value is List ? value.whereType<String>().toList() : const [];
    }

    return UserPreferences(
      movements: readList('movements'),
      artworkTypes: readList('artworkTypes'),
      colors: readList('colors'),
      themes: readList('themes'),
      periods: readList('periods'),
      version:
          data?['version'] as int? ?? ArtTasteVocabulary.preferencesVersion,
    );
  }

  final List<String> movements;
  final List<String> artworkTypes;
  final List<String> colors;
  final List<String> themes;
  final List<String> periods;
  final int version;

  Map<String, Object?> toMap() {
    return {
      'movements': List<String>.from(movements),
      'artworkTypes': List<String>.from(artworkTypes),
      'colors': List<String>.from(colors),
      'themes': List<String>.from(themes),
      'periods': List<String>.from(periods),
      'version': version,
    };
  }
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.preferences,
    required this.excludedTypes,
    required this.schemaVersion,
    required this.onboardingCompleted,
    this.design = ProfileDesign.defaults,
  });

  factory UserProfile.initial({required String uid, required String email}) {
    return UserProfile(
      uid: uid,
      email: email,
      preferences: UserPreferences.empty,
      excludedTypes: const [],
      schemaVersion: ArtTasteVocabulary.schemaVersion,
      onboardingCompleted: false,
    );
  }

  factory UserProfile.fromMap(Map<String, Object?> data) {
    final preferences = data['preferences'];

    return UserProfile(
      uid: data['uid'] as String? ?? '',
      email: data['email'] as String? ?? '',
      preferences: UserPreferences.fromMap(
        preferences is Map ? Map<String, Object?>.from(preferences) : null,
      ),
      excludedTypes:
          (data['excludedTypes'] as List?)?.whereType<String>().toList() ??
          const [],
      schemaVersion:
          data['schemaVersion'] as int? ?? ArtTasteVocabulary.schemaVersion,
      onboardingCompleted: data['onboardingCompleted'] as bool? ?? false,
      design: ProfileDesign.fromMap(
        data['profileDesign'] is Map
            ? Map<String, Object?>.from(data['profileDesign'] as Map)
            : null,
      ),
    );
  }

  final String uid;
  final String email;
  final UserPreferences preferences;
  final List<String> excludedTypes;
  final int schemaVersion;
  final bool onboardingCompleted;
  final ProfileDesign design;

  Map<String, Object?> toCreateMap() {
    return {
      'uid': uid,
      'email': email,
      'preferences': preferences.toMap(),
      'excludedTypes': List<String>.from(excludedTypes),
      'schemaVersion': schemaVersion,
      'onboardingCompleted': onboardingCompleted,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

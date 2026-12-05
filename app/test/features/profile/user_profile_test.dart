import 'package:arttaste/core/constants/art_taste_vocabulary.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('initial profile has the exact approved schema', () {
    final profile = UserProfile.initial(
      uid: 'firebase-uid',
      email: 'ada@example.com',
    );
    final data = profile.toCreateMap();

    expect(data.keys.toSet(), {
      'uid',
      'email',
      'preferences',
      'excludedTypes',
      'schemaVersion',
      'onboardingCompleted',
      'createdAt',
      'updatedAt',
    });
    expect(data['uid'], 'firebase-uid');
    expect(data['email'], 'ada@example.com');
    expect(data['schemaVersion'], 1);
    expect(data['onboardingCompleted'], isFalse);
    expect(data['createdAt'], isA<FieldValue>());
    expect(data['updatedAt'], isA<FieldValue>());

    final preferences = data['preferences']! as Map<String, Object?>;
    expect(preferences.keys.toSet(), {
      'movements',
      'artworkTypes',
      'colors',
      'themes',
      'periods',
      'version',
    });
    expect(preferences['movements'], isEmpty);
    expect(preferences['artworkTypes'], isEmpty);
    expect(preferences['colors'], isEmpty);
    expect(preferences['themes'], isEmpty);
    expect(preferences['periods'], isEmpty);
    expect(preferences['version'], 1);
    expect(data['excludedTypes'], isEmpty);
  });

  test('legacy profiles without onboardingCompleted are incomplete', () {
    final profile = UserProfile.fromMap({
      'uid': 'firebase-uid',
      'email': 'ada@example.com',
      'preferences': {
        'movements': <String>[],
        'artworkTypes': <String>[],
        'colors': <String>[],
        'themes': <String>[],
        'periods': <String>[],
        'version': 1,
      },
      'excludedTypes': <String>[],
      'schemaVersion': 1,
      'createdAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    });

    expect(profile.onboardingCompleted, isFalse);
  });

  test('vocabulary constants match the approved canonical values', () {
    expect(ArtTasteVocabulary.schemaVersion, 1);
    expect(ArtTasteVocabulary.preferencesVersion, 1);
    expect(ArtTasteVocabulary.movements, contains('post_impressionism'));
    expect(ArtTasteVocabulary.movements, contains('contemporary_art'));
    expect(ArtTasteVocabulary.artworkTypes, contains('digital_art'));
    expect(ArtTasteVocabulary.colors, [
      'warm',
      'cool',
      'pastel',
      'dark',
      'neutral',
    ]);
    expect(ArtTasteVocabulary.themes, contains('everyday_life'));
    expect(ArtTasteVocabulary.periods, contains('19th_century'));
  });
}

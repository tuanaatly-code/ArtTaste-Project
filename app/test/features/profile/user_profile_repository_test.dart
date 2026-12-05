import 'package:arttaste/core/errors/profile_failure.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/profile/data/user_profile_repository.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreUserProfileRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirestoreUserProfileRepository(firestore: firestore);
  });

  test('creates the exact initial profile at users/{uid}', () async {
    await repository.createProfile(
      const AppUser(uid: 'firebase-uid', email: 'ada@example.com'),
    );

    final document = await firestore
        .collection('users')
        .doc('firebase-uid')
        .get();
    expect(document.exists, isTrue);

    final data = document.data()!;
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
    expect(data['createdAt'], isA<Timestamp>());
    expect(data['updatedAt'], isA<Timestamp>());

    final preferences = data['preferences'] as Map<String, dynamic>;
    expect(preferences['movements'], isEmpty);
    expect(preferences['artworkTypes'], isEmpty);
    expect(preferences['colors'], isEmpty);
    expect(preferences['themes'], isEmpty);
    expect(preferences['periods'], isEmpty);
    expect(preferences['version'], 1);
    expect(data['excludedTypes'], isEmpty);
  });

  test('does not overwrite an existing profile or its preferences', () async {
    final existingPreferences = {
      'movements': ['cubism'],
      'artworkTypes': ['painting'],
      'colors': ['warm'],
      'themes': ['portrait'],
      'periods': ['modern'],
      'version': 1,
    };
    final original = {
      'uid': 'firebase-uid',
      'email': 'ada@example.com',
      'preferences': existingPreferences,
      'excludedTypes': ['sculpture'],
      'schemaVersion': 1,
      'createdAt': Timestamp.fromDate(DateTime.utc(2025, 1, 1)),
      'updatedAt': Timestamp.fromDate(DateTime.utc(2025, 1, 2)),
    };
    await firestore.collection('users').doc('firebase-uid').set(original);

    await repository.createProfile(
      const AppUser(uid: 'firebase-uid', email: 'ada@example.com'),
    );

    final data = (await firestore.collection('users').doc('firebase-uid').get())
        .data()!;
    expect(data['preferences'], existingPreferences);
    expect(data['excludedTypes'], ['sculpture']);
    expect(data['updatedAt'], original['updatedAt']);
  });

  test('completes onboarding without overwriting immutable fields', () async {
    final createdAt = Timestamp.fromDate(DateTime.utc(2025, 1, 1));
    await firestore.collection('users').doc('firebase-uid').set({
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
      'createdAt': createdAt,
      'updatedAt': createdAt,
    });

    await repository.completeOnboarding(
      uid: 'firebase-uid',
      preferences: const UserPreferences(
        movements: ['cubism', 'surrealism'],
        artworkTypes: ['painting'],
        colors: ['warm'],
        themes: ['portrait'],
        periods: ['modern'],
        version: 1,
      ),
      excludedTypes: const ['sculpture'],
    );

    final data = (await firestore.collection('users').doc('firebase-uid').get())
        .data()!;
    expect(data['onboardingCompleted'], isTrue);
    expect(data['schemaVersion'], 1);
    expect(data['email'], 'ada@example.com');
    expect(data['createdAt'], createdAt);
    expect(data['updatedAt'], isNot(createdAt));
    expect((data['preferences'] as Map)['movements'], ['cubism', 'surrealism']);
    expect(data['excludedTypes'], ['sculpture']);
  });

  test(
    'reads legacy profiles without onboardingCompleted as incomplete',
    () async {
      await firestore.collection('users').doc('firebase-uid').set({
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

      final profile = await repository.watchProfile('firebase-uid').first;
      expect(profile?.onboardingCompleted, isFalse);
    },
  );

  test('rejects a profile without an email before writing', () async {
    await expectLater(
      repository.createProfile(const AppUser(uid: 'firebase-uid')),
      throwsA(
        isA<ProfileFailure>().having(
          (error) => error.message,
          'message',
          contains('no email address'),
        ),
      ),
    );

    final document = await firestore
        .collection('users')
        .doc('firebase-uid')
        .get();
    expect(document.exists, isFalse);
  });

  test('maps a permission-denied Firestore failure', () async {
    final deniedRepository = FirestoreUserProfileRepository(
      firestore: _PermissionDeniedFirestore(),
    );

    await expectLater(
      deniedRepository.createProfile(
        const AppUser(uid: 'firebase-uid', email: 'ada@example.com'),
      ),
      throwsA(
        isA<ProfileFailure>().having(
          (error) => error.message,
          'message',
          contains('denied'),
        ),
      ),
    );
  });

  test('maps other Firestore failures to a generic profile error', () async {
    final unavailableRepository = FirestoreUserProfileRepository(
      firestore: _UnavailableFirestore(),
    );

    await expectLater(
      unavailableRepository.createProfile(
        const AppUser(uid: 'firebase-uid', email: 'ada@example.com'),
      ),
      throwsA(
        isA<ProfileFailure>().having(
          (error) => error.message,
          'message',
          contains('could not be saved'),
        ),
      ),
    );
  });
}

class _PermissionDeniedFirestore extends FakeFirebaseFirestore {
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    throw FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
    );
  }
}

class _UnavailableFirestore extends FakeFirebaseFirestore {
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
  }
}

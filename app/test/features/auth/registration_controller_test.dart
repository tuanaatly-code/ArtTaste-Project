import 'package:arttaste/core/errors/auth_error_mapper.dart';
import 'package:arttaste/core/errors/profile_failure.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/application/registration_controller.dart';
import 'package:arttaste/features/profile/application/user_profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_user_profile_repository.dart';

void main() {
  late FakeAuthRepository auth;
  late FakeUserProfileRepository profiles;
  late ProviderContainer container;

  setUp(() {
    auth = FakeAuthRepository();
    profiles = FakeUserProfileRepository();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        userProfileRepositoryProvider.overrideWithValue(profiles),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await auth.dispose();
  });

  test(
    'registration creates exactly one profile after auth succeeds',
    () async {
      await container
          .read(registrationControllerProvider.notifier)
          .register(email: 'new@example.com', password: 'secret123');

      final state = container.read(registrationControllerProvider);
      expect(state.hasError, isFalse);
      expect(profiles.createCalls, 1);
      expect(profiles.lastUser?.uid, 'test-uid');
      expect(profiles.lastUser?.email, 'new@example.com');
      expect(auth.deleteCalls, 0);
      expect(container.read(registrationErrorMessageProvider), isNull);
    },
  );

  test('profile failure removes the newly created auth account', () async {
    profiles.error = const ProfileFailure(
      'Profile creation was denied. Please contact support.',
    );

    await container
        .read(registrationControllerProvider.notifier)
        .register(email: 'new@example.com', password: 'secret123');

    final state = container.read(registrationControllerProvider);
    expect(state.hasError, isTrue);
    expect(state.error, isA<ProfileFailure>());
    expect(auth.currentUser, isNull);
    expect(auth.deleteCalls, 1);

    final message = container.read(registrationErrorMessageProvider);
    expect(message, contains('Your account was removed'));
  });

  test('other Firestore failures are surfaced and cleaned up', () async {
    profiles.error = Exception('network down');

    await container
        .read(registrationControllerProvider.notifier)
        .register(email: 'new@example.com', password: 'secret123');

    expect(container.read(registrationControllerProvider).hasError, isTrue);
    expect(auth.currentUser, isNull);
    expect(
      container.read(registrationErrorMessageProvider),
      contains('profile could not be saved'),
    );
  });

  test('signs the user out if deleting the auth account fails', () async {
    profiles.error = const ProfileFailure('Profile creation failed.');
    auth.deleteError = Exception('delete failed');

    await container
        .read(registrationControllerProvider.notifier)
        .register(email: 'new@example.com', password: 'secret123');

    expect(auth.currentUser, isNull);
    expect(auth.deleteCalls, 1);
    expect(
      container.read(registrationErrorMessageProvider),
      contains('may still exist'),
    );
  });

  test('reports a cleanup failure if delete and sign-out both fail', () async {
    profiles.error = const ProfileFailure('Profile creation failed.');
    auth.deleteError = Exception('delete failed');
    auth.signOutError = Exception('sign-out failed');

    await container
        .read(registrationControllerProvider.notifier)
        .register(email: 'new@example.com', password: 'secret123');

    expect(auth.currentUser, isNotNull);
    expect(
      container.read(registrationErrorMessageProvider),
      contains('cleanup failed'),
    );
  });

  test('sign-in never creates a profile', () async {
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'ada@example.com', password: 'secret123');

    expect(profiles.createCalls, 0);
    expect(auth.currentUser?.email, 'ada@example.com');
  });

  test('successful sign-up clears a previous auth error', () async {
    auth.signInError = const AuthFailure('Email or password is incorrect.');
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'missing@example.com', password: 'wrong');
    expect(container.read(authControllerProvider).hasError, isTrue);

    auth.signInError = null;
    await container
        .read(registrationControllerProvider.notifier)
        .register(email: 'new@example.com', password: 'secret123');

    expect(container.read(authControllerProvider).hasError, isFalse);
    expect(container.read(registrationControllerProvider).hasError, isFalse);
    expect(profiles.createCalls, 1);
  });

  test('auth registration failure does not attempt profile creation', () async {
    auth.signUpError = const AuthFailure('Email already in use.');

    await container
        .read(registrationControllerProvider.notifier)
        .register(email: 'new@example.com', password: 'secret123');

    final state = container.read(registrationControllerProvider);
    expect(state.hasError, isTrue);
    expect(state.error, isA<AuthFailure>());
    expect(profiles.createCalls, 0);
    expect(auth.deleteCalls, 0);
  });
}

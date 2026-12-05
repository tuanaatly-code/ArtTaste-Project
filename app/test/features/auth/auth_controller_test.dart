import 'package:arttaste/core/errors/auth_error_mapper.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = FakeAuthRepository();
    container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
  });

  tearDown(() async {
    container.dispose();
    await repository.dispose();
  });

  test('sign-in success reaches AsyncData', () async {
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'ada@example.com', password: 'secret123');

    final state = container.read(authControllerProvider);
    expect(state.hasError, isFalse);
    expect(state.isLoading, isFalse);
    expect(repository.currentUser?.email, 'ada@example.com');
  });

  test('sign-in error is exposed as AuthFailure', () async {
    repository.signInError = const AuthFailure(
      'Email or password is incorrect.',
    );

    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'ada@example.com', password: 'wrong');

    final state = container.read(authControllerProvider);
    expect(state.hasError, isTrue);
    expect(state.error, isA<AuthFailure>());
    expect(
      (state.error! as AuthFailure).message,
      'Email or password is incorrect.',
    );
  });

  test('a successful sign-in clears the previous error', () async {
    repository.signInError = const AuthFailure(
      'Email or password is incorrect.',
    );
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'missing@example.com', password: 'wrong');
    expect(container.read(authControllerProvider).hasError, isTrue);

    repository.signInError = null;
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'ada@example.com', password: 'secret123');

    final state = container.read(authControllerProvider);
    expect(state.hasError, isFalse);
    expect(state.error, isNull);
  });

  test('a new failed attempt exposes only its current error', () async {
    repository.signInError = const AuthFailure('First failure.');
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'ada@example.com', password: 'wrong');
    expect(
      (container.read(authControllerProvider).error! as AuthFailure).message,
      'First failure.',
    );

    repository.signInError = const AuthFailure('Second failure.');
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'ada@example.com', password: 'wrong-again');

    expect(
      (container.read(authControllerProvider).error! as AuthFailure).message,
      'Second failure.',
    );
  });

  test('sign-out clears the fake user', () async {
    repository.currentUser = const AppUser(
      uid: 'test-uid',
      email: 'ada@example.com',
    );

    await container.read(authControllerProvider.notifier).signOut();

    expect(repository.currentUser, isNull);
  });
}

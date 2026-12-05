import 'package:arttaste/core/errors/profile_failure.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/onboarding/application/onboarding_controller.dart';
import 'package:arttaste/features/profile/application/user_profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_user_profile_repository.dart';

void main() {
  late FakeAuthRepository auth;
  late FakeUserProfileRepository profiles;
  late ProviderContainer container;

  setUp(() async {
    auth = FakeAuthRepository()
      ..currentUser = const AppUser(uid: 'ada', email: 'ada@example.com');
    profiles = FakeUserProfileRepository();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        authStateProvider.overrideWith(
          (ref) => Stream<AppUser?>.value(
            const AppUser(uid: 'ada', email: 'ada@example.com'),
          ),
        ),
        userProfileRepositoryProvider.overrideWithValue(profiles),
      ],
    );
    container.listen(authStateProvider, (previous, next) {});
    await Future<void>.delayed(Duration.zero);
  });

  tearDown(() async {
    container.dispose();
    await auth.dispose();
    await profiles.dispose();
  });

  test('supports selection, forward, and back navigation', () {
    final controller = container.read(onboardingControllerProvider.notifier);

    controller.toggle('cubism');
    expect(container.read(onboardingControllerProvider).movements, {'cubism'});

    controller.next();
    expect(container.read(onboardingControllerProvider).stepIndex, 1);

    controller.toggle('painting');
    controller.back();
    expect(container.read(onboardingControllerProvider).stepIndex, 0);
    expect(container.read(onboardingControllerProvider).movements, {'cubism'});
  });

  test('persists canonical ordered preferences and completion state', () async {
    final controller = container.read(onboardingControllerProvider.notifier);

    controller.toggle('surrealism');
    controller.toggle('cubism');
    controller.next();
    controller.toggle('painting');
    controller.next();
    controller.toggle('warm');
    controller.next();
    controller.toggle('portrait');
    controller.next();
    controller.toggle('modern');
    controller.next();
    controller.toggle('sculpture');

    await controller.complete();

    final state = container.read(onboardingControllerProvider);
    expect(state.isSaving, isFalse);
    expect(state.errorMessage, isNull);
    expect(profiles.completeCalls, 1);
    expect(profiles.lastPreferences!.movements, ['surrealism', 'cubism']);
    expect(profiles.lastPreferences!.artworkTypes, ['painting']);
    expect(profiles.lastPreferences!.colors, ['warm']);
    expect(profiles.lastPreferences!.themes, ['portrait']);
    expect(profiles.lastPreferences!.periods, ['modern']);
    expect(profiles.lastExcludedTypes, ['sculpture']);
    expect(profiles.lastUid, 'ada');
  });

  test('supports multiple color selections and preserves identifiers', () async {
    final controller = container.read(onboardingControllerProvider.notifier);

    controller.next();
    controller.next();
    controller.toggle('warm');
    controller.toggle('cool');
    expect(container.read(onboardingControllerProvider).colors, {
      'warm',
      'cool',
    });

    controller.toggle('warm');
    expect(container.read(onboardingControllerProvider).colors, {'cool'});

    controller.next();
    controller.next();
    controller.next();
    await controller.complete();

    expect(profiles.lastPreferences!.colors, ['cool']);
  });

  test('shows a profile failure and allows retry state', () async {
    profiles.completeError = const ProfileFailure(
      'Could not save preferences.',
    );
    final controller = container.read(onboardingControllerProvider.notifier);

    await controller.complete();

    final state = container.read(onboardingControllerProvider);
    expect(state.errorMessage, 'Could not save preferences.');
    expect(state.isSaving, isFalse);
  });
}

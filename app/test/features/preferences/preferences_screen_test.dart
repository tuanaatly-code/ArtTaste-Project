import 'package:arttaste/app/theme.dart';
import 'package:arttaste/core/errors/profile_failure.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/preferences/presentation/preferences_screen.dart';
import 'package:arttaste/features/profile/application/user_profile_providers.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_user_profile_repository.dart';

void main() {
  late FakeUserProfileRepository repository;
  late UserProfile profile;

  setUp(() {
    repository = FakeUserProfileRepository();
    profile = const UserProfile(
      uid: 'alice',
      email: 'alice@example.com',
      preferences: UserPreferences(
        movements: ['impressionism'],
        artworkTypes: ['painting'],
        colors: ['warm'],
        themes: ['nature'],
        periods: ['19th_century'],
        version: 1,
      ),
      excludedTypes: ['sculpture'],
      schemaVersion: 1,
      onboardingCompleted: true,
    );
    repository.currentProfile = profile;
  });

  tearDown(() async {
    await repository.dispose();
  });

  Widget app() => ProviderScope(
    overrides: [
      authStateProvider.overrideWith(
        (ref) => Stream.value(
          const AppUser(uid: 'alice', email: 'alice@example.com'),
        ),
      ),
      userProfileRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp(
      theme: buildArtTasteTheme(),
      home: const PreferencesScreen(),
    ),
  );

  testWidgets('loads current selections and saves changed preferences', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('My Preferences'), findsWidgets);
    expect(find.widgetWithText(FilterChip, 'Impressionism'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Sculpture'), findsWidgets);

    await tester.tap(find.widgetWithText(FilterChip, 'Baroque'));
    await tester.tap(find.widgetWithText(FilterChip, 'Impressionism'));
    await tester.pump();

    await tester.scrollUntilVisible(
      find.text('Save Changes'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(repository.lastPreferences?.movements, ['baroque']);
    expect(repository.lastExcludedTypes, ['sculpture']);
    expect(repository.currentProfile?.onboardingCompleted, isTrue);
  });

  testWidgets('saving error is visible and does not change onboarding', (
    tester,
  ) async {
    repository.completeError = const ProfileFailure('Save failed.');
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, 'Baroque'));
    await tester.scrollUntilVisible(
      find.text('Save Changes'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(
      find.text('Your preferences could not be saved. Please try again.'),
      findsWidgets,
    );
    expect(profile.onboardingCompleted, isTrue);
  });
}

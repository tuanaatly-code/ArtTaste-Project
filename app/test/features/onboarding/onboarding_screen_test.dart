import 'package:arttaste/app/theme.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/onboarding/presentation/onboarding_screen.dart';
import 'package:arttaste/features/profile/application/user_profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_user_profile_repository.dart';

void main() {
  testWidgets('selects preferences and moves between onboarding steps', (
    tester,
  ) async {
    final auth = FakeAuthRepository()
      ..currentUser = const AppUser(uid: 'ada', email: 'ada@example.com');
    final profiles = FakeUserProfileRepository();
    addTearDown(auth.dispose);
    addTearDown(profiles.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          userProfileRepositoryProvider.overrideWithValue(profiles),
          authStateProvider.overrideWith(
            (ref) => Stream<AppUser?>.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const OnboardingScreen(),
        ),
      ),
    );

    expect(find.text('What movements move you?'), findsOneWidget);
    expect(find.text('STEP 1 OF 6'), findsOneWidget);

    await tester.ensureVisible(find.text('Cubism'));
    await tester.tap(find.text('Cubism'));
    await tester.pump();
    final selectedChip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Cubism'),
    );
    expect(selectedChip.selected, isTrue);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('What kinds of art?'), findsOneWidget);
    expect(find.text('STEP 2 OF 6'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();

    expect(find.text('What movements move you?'), findsOneWidget);
  });
}

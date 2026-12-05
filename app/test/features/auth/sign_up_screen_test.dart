import 'package:arttaste/app/theme.dart';
import 'package:arttaste/core/errors/profile_failure.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/presentation/sign_up_screen.dart';
import 'package:arttaste/features/profile/application/user_profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_user_profile_repository.dart';

void main() {
  testWidgets('sign-up shows a profile failure and cleans up auth', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    final profiles = FakeUserProfileRepository()
      ..error = const ProfileFailure('Profile creation was denied.');
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          userProfileRepositoryProvider.overrideWithValue(profiles),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const SignUpScreen(),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'ada@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.enterText(find.byType(TextFormField).at(2), 'secret123');
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Profile creation was denied.'), findsOneWidget);
    expect(find.textContaining('Your account was removed'), findsOneWidget);
    expect(auth.currentUser, isNull);
  });
}

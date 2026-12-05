import 'package:arttaste/app/app.dart';
import 'package:arttaste/core/errors/auth_error_mapper.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/catalog/application/catalog_providers.dart';
import 'package:arttaste/features/catalog/domain/artwork.dart';
import 'package:arttaste/features/profile/application/user_profile_providers.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:arttaste/features/recommendations/application/recommendation_providers.dart';
import 'package:arttaste/features/recommendations/domain/recommendation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_auth_repository.dart';

void main() {
  testWidgets('successful sign-in does not carry an error onto home', (
    tester,
  ) async {
    final repository = FakeAuthRepository()
      ..signInError = const AuthFailure('Email or password is incorrect.');
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          artworkCatalogProvider.overrideWith(
            (ref) => Stream<List<Artwork>>.value(const []),
          ),
          recommendationFeedProvider.overrideWith(
            (ref) => Future<List<Recommendation>>.value(const []),
          ),
          authRepositoryProvider.overrideWithValue(repository),
          userProfileProvider.overrideWith(
            (ref) => Stream<UserProfile?>.value(
              const UserProfile(
                uid: 'test-uid',
                email: 'ada@example.com',
                preferences: UserPreferences.empty,
                excludedTypes: [],
                schemaVersion: 1,
                onboardingCompleted: true,
              ),
            ),
          ),
        ],
        child: const ArtTasteApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).first,
      'missing@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'wrong-password');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Email or password is incorrect.'), findsOneWidget);

    repository.signInError = null;
    await tester.enterText(find.byType(TextFormField).first, 'ada@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'secret123');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Discover.'), findsOneWidget);
    expect(find.text('Email or password is incorrect.'), findsNothing);
  });
}

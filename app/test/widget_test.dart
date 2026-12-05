import 'package:arttaste/app/app.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/catalog/application/catalog_providers.dart';
import 'package:arttaste/features/catalog/domain/artwork.dart';
import 'package:arttaste/features/profile/application/user_profile_providers.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:arttaste/features/recommendations/application/recommendation_providers.dart';
import 'package:arttaste/features/recommendations/domain/recommendation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_user_profile_repository.dart';

void main() {
  testWidgets('unauthenticated user is routed to sign in', (tester) async {
    final repository = FakeAuthRepository();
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
          authStateProvider.overrideWith((ref) => Stream<AppUser?>.value(null)),
          userProfileProvider.overrideWith(
            (ref) => Stream<UserProfile?>.value(null),
          ),
        ],
        child: const ArtTasteApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('authenticated user with completed onboarding is routed home', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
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
          authStateProvider.overrideWith(
            (ref) => Stream<AppUser?>.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
          userProfileProvider.overrideWith(
            (ref) => Stream<UserProfile?>.value(
              const UserProfile(
                uid: 'ada',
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

    expect(find.text('Discover.'), findsOneWidget);
  });

  testWidgets('authenticated user with incomplete onboarding is routed to it', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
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
          authStateProvider.overrideWith(
            (ref) => Stream<AppUser?>.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
          userProfileProvider.overrideWith(
            (ref) => Stream<UserProfile?>.value(
              const UserProfile(
                uid: 'ada',
                email: 'ada@example.com',
                preferences: UserPreferences.empty,
                excludedTypes: [],
                schemaVersion: 1,
                onboardingCompleted: false,
              ),
            ),
          ),
        ],
        child: const ArtTasteApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('A collection shaped by you.'), findsOneWidget);
    expect(find.text('What movements move you?'), findsOneWidget);
  });

  testWidgets('create-account link opens sign up', (tester) async {
    final repository = FakeAuthRepository();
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
          authStateProvider.overrideWith((ref) => Stream<AppUser?>.value(null)),
          userProfileProvider.overrideWith(
            (ref) => Stream<UserProfile?>.value(null),
          ),
        ],
        child: const ArtTasteApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    expect(find.text('Begin your collection.'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
  });

  testWidgets('finishing onboarding routes to home', (tester) async {
    final auth = FakeAuthRepository()
      ..currentUser = const AppUser(uid: 'ada', email: 'ada@example.com');
    final profiles = FakeUserProfileRepository()
      ..currentProfile = UserProfile.initial(
        uid: 'ada',
        email: 'ada@example.com',
      );
    addTearDown(auth.dispose);
    addTearDown(profiles.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          artworkCatalogProvider.overrideWith(
            (ref) => Stream<List<Artwork>>.value(const []),
          ),
          recommendationFeedProvider.overrideWith(
            (ref) => Future<List<Recommendation>>.value(const []),
          ),
          authRepositoryProvider.overrideWithValue(auth),
          userProfileRepositoryProvider.overrideWithValue(profiles),
        ],
        child: const ArtTasteApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('What movements move you?'), findsOneWidget);

    for (var index = 0; index < 5; index++) {
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Anything to leave out?'), findsOneWidget);
    await tester.ensureVisible(find.text('Finish onboarding'));
    await tester.tap(find.text('Finish onboarding'));
    await tester.pumpAndSettle();

    expect(find.text('Discover.'), findsOneWidget);
    expect(profiles.completeCalls, 1);
  });
}

import 'dart:async';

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

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_user_profile_repository.dart';

void main() {
  late StreamController<AppUser?> authEvents;
  late FakeAuthRepository authRepository;
  late FakeUserProfileRepository profiles;

  setUp(() {
    authEvents = StreamController<AppUser?>.broadcast();
    authRepository = FakeAuthRepository();
    profiles = FakeUserProfileRepository()..delayProfile = true;
  });

  tearDown(() async {
    await authEvents.close();
    await authRepository.dispose();
    await profiles.dispose();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          artworkCatalogProvider.overrideWith(
            (ref) => Stream<List<Artwork>>.value(const []),
          ),
          recommendationFeedProvider.overrideWith(
            (ref) => Future<List<Recommendation>>.value(const []),
          ),
          authRepositoryProvider.overrideWithValue(authRepository),
          authStateProvider.overrideWith((ref) => authEvents.stream),
          userProfileRepositoryProvider.overrideWithValue(profiles),
        ],
        child: const ArtTasteApp(),
      ),
    );
    await tester.pump();
  }

  Future<void> signIn(WidgetTester tester, AppUser user) async {
    authEvents.add(user);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  UserProfile profile({
    required String uid,
    required String email,
    required bool completed,
  }) {
    return UserProfile(
      uid: uid,
      email: email,
      preferences: UserPreferences.empty,
      excludedTypes: const [],
      schemaVersion: 1,
      onboardingCompleted: completed,
    );
  }

  testWidgets('auth stream failure exits the splash instead of hanging', (
    tester,
  ) async {
    await pumpApp(tester);

    authEvents.addError(StateError('auth unavailable'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Welcome back.'), findsOneWidget);
  });

  testWidgets(
    'retained null profile does not render onboarding while loading',
    (tester) async {
      await pumpApp(tester);
      authEvents.add(null);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await signIn(tester, const AppUser(uid: 'ada', email: 'ada@example.com'));

      expect(find.text('Opening your collection'), findsWidgets);
      expect(find.text('A collection shaped by you.'), findsNothing);

      profiles.emitProfile(
        profile(uid: 'ada', email: 'ada@example.com', completed: true),
      );
      await tester.pumpAndSettle();

      expect(find.text('Discover.'), findsOneWidget);
      expect(find.text('A collection shaped by you.'), findsNothing);
    },
  );

  testWidgets('incomplete profile shows onboarding after profile resolves', (
    tester,
  ) async {
    await pumpApp(tester);
    authEvents.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await signIn(tester, const AppUser(uid: 'ada', email: 'ada@example.com'));
    expect(find.text('A collection shaped by you.'), findsNothing);

    profiles.emitProfile(
      profile(uid: 'ada', email: 'ada@example.com', completed: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('A collection shaped by you.'), findsOneWidget);
    expect(find.text('What movements move you?'), findsOneWidget);
  });

  testWidgets('a previous user profile cannot determine the next route', (
    tester,
  ) async {
    await pumpApp(tester);
    authEvents.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await signIn(tester, const AppUser(uid: 'ada', email: 'ada@example.com'));
    profiles.emitProfile(
      profile(uid: 'ada', email: 'ada@example.com', completed: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Discover.'), findsOneWidget);

    await signIn(tester, const AppUser(uid: 'bea', email: 'bea@example.com'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('Opening your collection', skipOffstage: false),
      findsWidgets,
    );
    expect(find.text('For you.'), findsNothing);

    profiles.emitProfile(
      profile(uid: 'bea', email: 'bea@example.com', completed: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('Discover.'), findsOneWidget);
  });

  testWidgets('profile load errors show an error state instead of onboarding', (
    tester,
  ) async {
    await pumpApp(tester);
    authEvents.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await signIn(tester, const AppUser(uid: 'ada', email: 'ada@example.com'));
    expect(
      find.text('Opening your collection', skipOffstage: false),
      findsWidgets,
    );
    profiles.emitProfileError(Exception('network unavailable'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('We could not load your profile.', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('A collection shaped by you.'), findsNothing);
  });
}

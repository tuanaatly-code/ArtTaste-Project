import 'package:arttaste/app/theme.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/interactions/application/interaction_providers.dart';
import 'package:arttaste/features/interactions/domain/user_interaction.dart';
import 'package:arttaste/features/profile/application/user_profile_providers.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:arttaste/features/profile/presentation/profile_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_recommendation_interactions.dart';
import '../../helpers/fake_user_profile_repository.dart';

void main() {
  late FakeUserProfileRepository profiles;
  late FakeInteractionRepository interactions;

  setUp(() {
    profiles = FakeUserProfileRepository();
    interactions = FakeInteractionRepository();
  });

  tearDown(() async {
    await profiles.dispose();
    await interactions.dispose();
  });

  UserProfile profile({
    List<String> movements = const [],
    List<String> themes = const ['nature'],
  }) {
    return UserProfile(
      uid: 'ada',
      email: 'ada@example.com',
      preferences: UserPreferences(
        movements: movements,
        artworkTypes: const ['painting'],
        colors: const ['warm'],
        themes: themes,
        periods: const [],
        version: 1,
      ),
      excludedTypes: const ['sculpture'],
      schemaVersion: 1,
      onboardingCompleted: true,
    );
  }

  Widget app() {
    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: '/saved',
          builder: (context, state) => const Text('Collection destination'),
        ),
        GoRoute(
          path: '/preferences',
          builder: (context, state) => const Text('Preferences destination'),
        ),
        GoRoute(
          path: '/sign-in',
          builder: (context, state) => const Text('Sign-in destination'),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        authStateProvider.overrideWith(
          (ref) => Stream<AppUser?>.value(
            const AppUser(uid: 'ada', email: 'ada@example.com'),
          ),
        ),
        userProfileRepositoryProvider.overrideWithValue(profiles),
        interactionRepositoryProvider.overrideWithValue(interactions),
      ],
      child: MaterialApp.router(
        theme: buildArtTasteTheme(),
        routerConfig: router,
      ),
    );
  }

  testWidgets('loads profile, identity, preferences and collection counts', (
    tester,
  ) async {
    profiles.currentProfile = profile();
    await interactions.setSaved(uid: 'ada', artworkId: 'met_1', saved: true);
    await interactions.setReaction(
      uid: 'ada',
      artworkId: 'met_2',
      reaction: InteractionReaction.like,
    );

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('My ArtTaste'), findsWidgets);
    expect(find.text('ada@example.com'), findsWidgets);
    expect(find.text('The Nature Seeker'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Nature'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Nature'), findsOneWidget);
    expect(find.text('Warm'), findsOneWidget);
    expect(find.text('Sculpture'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('1 saved'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('1 saved'), findsOneWidget);
    expect(find.textContaining('1 liked'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Edit My Preferences'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Edit My Preferences'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Log out'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Log out'), findsOneWidget);
  });

  testWidgets('identity updates when the saved profile changes', (tester) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('The Nature Seeker'), findsOneWidget);

    profiles.emitProfile(
      profile(
        movements: ['renaissance'],
        themes: [],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('The Renaissance Romantic'), findsOneWidget);
    expect(find.text('The Nature Seeker'), findsNothing);
  });

  testWidgets('opens the existing collection and preferences routes', (
    tester,
  ) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Open my collection'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Open my collection'));
    await tester.pumpAndSettle();
    expect(find.text('Collection destination'), findsOneWidget);

    GoRouter.of(tester.element(find.text('Collection destination'))).pop();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Edit My Preferences'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Edit My Preferences'));
    await tester.pumpAndSettle();
    expect(find.text('Preferences destination'), findsOneWidget);
  });

  testWidgets('logout uses the existing authentication controller', (
    tester,
  ) async {
    profiles.currentProfile = profile();
    final auth = FakeAuthRepository()
      ..currentUser = const AppUser(uid: 'ada', email: 'ada@example.com');
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          authStateProvider.overrideWith(
            (ref) => Stream<AppUser?>.value(auth.currentUser),
          ),
          userProfileRepositoryProvider.overrideWithValue(profiles),
          interactionRepositoryProvider.overrideWithValue(interactions),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Log out'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Log out'));
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(auth.currentUser, isNull);
  });

  testWidgets('shows a login action when there is no authenticated user', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream<AppUser?>.value(null),
          ),
          userProfileRepositoryProvider.overrideWithValue(profiles),
          interactionRepositoryProvider.overrideWithValue(interactions),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not signed in'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Log in'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Log in'), findsOneWidget);
  });
}

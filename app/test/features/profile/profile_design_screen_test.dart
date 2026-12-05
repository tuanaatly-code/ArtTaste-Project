import 'package:arttaste/app/theme.dart';
import 'package:arttaste/core/errors/profile_failure.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/catalog/application/catalog_providers.dart';
import 'package:arttaste/features/catalog/domain/artwork.dart';
import 'package:arttaste/features/interactions/application/interaction_providers.dart';
import 'package:arttaste/features/profile/application/user_profile_providers.dart';
import 'package:arttaste/features/profile/domain/profile_design.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';
import 'package:arttaste/features/profile/presentation/profile_design_screen.dart';
import 'package:arttaste/features/profile/presentation/profile_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/catalog_fixtures.dart';
import '../../helpers/fake_recommendation_interactions.dart';
import '../../helpers/fake_user_profile_repository.dart';

void main() {
  late FakeUserProfileRepository profiles;
  late FakeInteractionRepository interactions;
  late List<Artwork> catalog;

  setUp(() {
    profiles = FakeUserProfileRepository();
    interactions = FakeInteractionRepository();
    catalog = [
      sampleArtwork(
        artworkId: 'met_1',
        title: 'Saved Work',
        artist: 'Ada Example',
        imageUrl: null,
      ),
      sampleArtwork(
        artworkId: 'met_2',
        title: 'Private Work',
        artist: 'Bea Example',
        imageUrl: null,
      ),
    ];
  });

  tearDown(() async {
    await profiles.dispose();
    await interactions.dispose();
  });

  UserProfile profile({ProfileDesign design = ProfileDesign.defaults}) {
    return UserProfile(
      uid: 'ada',
      email: 'ada@example.com',
      preferences: const UserPreferences(
        movements: ['impressionism'],
        artworkTypes: ['painting'],
        colors: ['warm'],
        themes: ['nature'],
        periods: [],
        version: 1,
      ),
      excludedTypes: const [],
      schemaVersion: 1,
      onboardingCompleted: true,
      design: design,
    );
  }

  Widget app({Widget home = const ProfileDesignScreen()}) {
    return ProviderScope(
      overrides: [
        authStateProvider.overrideWith(
          (ref) => Stream<AppUser?>.value(
            const AppUser(uid: 'ada', email: 'ada@example.com'),
          ),
        ),
        userProfileRepositoryProvider.overrideWithValue(profiles),
        interactionRepositoryProvider.overrideWithValue(interactions),
        artworkCatalogProvider.overrideWith(
          (ref) => Stream<List<Artwork>>.value(catalog),
        ),
      ],
      child: MaterialApp(theme: buildArtTasteTheme(), home: home),
    );
  }

  Widget routedApp() {
    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/profile',
          builder: (context, state) => const _ProfileEntry(),
        ),
        GoRoute(
          path: '/profile/design',
          builder: (context, state) => const ProfileDesignScreen(),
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
        artworkCatalogProvider.overrideWith(
          (ref) => Stream<List<Artwork>>.value(catalog),
        ),
      ],
      child: MaterialApp.router(
        theme: buildArtTasteTheme(),
        routerConfig: router,
      ),
    );
  }

  Widget stackedApp() {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => const _HomeEntry(),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const _ProfileEntry(),
        ),
        GoRoute(
          path: '/profile/design',
          builder: (context, state) => const ProfileDesignScreen(),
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
        artworkCatalogProvider.overrideWith(
          (ref) => Stream<List<Artwork>>.value(catalog),
        ),
      ],
      child: MaterialApp.router(
        theme: buildArtTasteTheme(),
        routerConfig: router,
      ),
    );
  }

  testWidgets('save preserves Profile back navigation to the previous screen', (
    tester,
  ) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(stackedApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open design'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Art Journal'));
    await tester.scrollUntilVisible(
      find.text('Save profile design'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Save profile design'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save profile design'));
    await tester.pumpAndSettle();

    expect(find.text('Profile Design'), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('back remains available while profile data loads', (tester) async {
    profiles.delayProfile = true;
    await tester.pumpWidget(routedApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open design'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Profile Design'), findsOneWidget);
    expect(find.byTooltip('Back to profile'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to profile'));
    await tester.pumpAndSettle();
    expect(find.text('My ArtTaste'), findsWidgets);
  });

  testWidgets('back remains after choosing a new design', (tester) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(routedApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open design'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Art Journal'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back to profile'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile Design'), findsNothing);
  });

  testWidgets('profile → design keeps a visible back control to profile', (
    tester,
  ) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(routedApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open design'));
    await tester.pumpAndSettle();

    expect(find.text('Profile Design'), findsOneWidget);
    expect(find.byTooltip('Back to profile'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to profile'));
    await tester.pumpAndSettle();

    expect(find.text('Profile Design'), findsNothing);
    expect(find.text('My ArtTaste'), findsWidgets);
  });

  testWidgets('system back leaves design editor and returns to profile', (
    tester,
  ) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(routedApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open design'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Profile Design'), findsNothing);
    expect(find.text('My ArtTaste'), findsWidgets);
  });

  testWidgets('Cancel returns to profile without saving a draft', (tester) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(routedApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open design'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Art Journal'));
    await tester.scrollUntilVisible(
      find.text('Cancel'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Profile Design'), findsNothing);
    expect(profiles.lastDesign, isNull);
  });

  testWidgets('Save returns to profile and reopening still works', (tester) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(routedApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open design'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Art Journal'));
    await tester.scrollUntilVisible(
      find.text('Save profile design'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Save profile design'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save profile design'));
    await tester.pumpAndSettle();

    expect(find.text('Profile Design'), findsNothing);
    expect(profiles.lastDesign?.templateId, ProfileTemplates.artJournal);

    await tester.tap(find.text('Open design'));
    await tester.pumpAndSettle();
    expect(find.text('Profile Design'), findsOneWidget);
    expect(find.byTooltip('Back to profile'), findsOneWidget);
  });

  testWidgets('selects a template and saves it to the profile', (tester) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Art Journal'));
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cool'));
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -700),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save profile design'));
    await tester.pumpAndSettle();

    expect(profiles.lastDesign?.templateId, ProfileTemplates.artJournal);
    expect(profiles.lastDesign?.accentId, ProfileAccents.cool);
    expect(profiles.lastDesign?.featuredArtworkIds, isEmpty);
  });

  testWidgets('only explicitly selected works are featured', (tester) async {
    profiles.currentProfile = profile();
    await interactions.setSaved(
      uid: 'ada',
      artworkId: 'met_1',
      saved: true,
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(
      profiles.currentProfile?.design.featuredArtworkIds,
      isEmpty,
    );
    await tester.scrollUntilVisible(
      find.text('Saved Work'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -700),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save profile design'));
    await tester.pumpAndSettle();

    expect(
      profiles.lastDesign?.featuredArtworkIds,
      contains('met_1'),
    );
    expect(
      profiles.lastDesign?.featuredArtworkIds,
      isNot(contains('met_2')),
    );
  });

  testWidgets('offers a private empty state when there is nothing to feature', (
    tester,
  ) async {
    profiles.currentProfile = profile();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.textContaining('Save or like a few works first'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.textContaining('Save or like a few works first'),
      findsOneWidget,
    );
    expect(
      find.text('Private Work'),
      findsNothing,
    );
  });

  testWidgets('profile renders the selected template and featured works', (
    tester,
  ) async {
    profiles.currentProfile = profile(
      design: const ProfileDesign(
        templateId: ProfileTemplates.artJournal,
        accentId: ProfileAccents.cool,
        featuredArtworkIds: ['met_1'],
      ),
    );
    await tester.pumpWidget(app(home: const ProfileScreen()));
    await tester.pumpAndSettle();

    expect(find.text('A personal art journal'), findsOneWidget);
    expect(find.text('Saved Work'), findsOneWidget);
    expect(find.text('Private Work'), findsNothing);
  });

  testWidgets('profile design fits a narrow phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    profiles.currentProfile = profile();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('all 25 template/accent combinations render without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final template in ProfileTemplates.all) {
      for (final accent in ProfileAccents.all) {
        profiles.currentProfile = profile(
          design: ProfileDesign(
            templateId: template,
            accentId: accent,
            featuredArtworkIds: const ['met_1'],
          ),
        );
        await tester.pumpWidget(app(home: const ProfileScreen()));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$template / $accent',
        );
      }
    }
  });

  testWidgets('saving failure stops the spinner and shows an error', (
    tester,
  ) async {
    profiles.currentProfile = profile();
    profiles.completeError = const ProfileFailure('Save failed.');
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Art Journal'));
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -700),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save profile design'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, 900),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Your profile design could not be saved. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'saving design does not put the profile provider into loading',
    (tester) async {
      profiles.currentProfile = profile();
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream<AppUser?>.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
          userProfileRepositoryProvider.overrideWithValue(profiles),
          interactionRepositoryProvider.overrideWithValue(interactions),
          artworkCatalogProvider.overrideWith(
            (ref) => Stream<List<Artwork>>.value(catalog),
          ),
        ],
      );
      addTearDown(container.dispose);
      final states = <AsyncValue<UserProfile?>>[];
      final subscription = container.listen<AsyncValue<UserProfile?>>(
        userProfileProvider,
        (previous, next) => states.add(next),
        fireImmediately: true,
      );
      addTearDown(subscription.close);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildArtTasteTheme(),
            home: const ProfileDesignScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      states.clear();

      await tester.tap(find.text('Art Journal'));
      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, -700),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save profile design'));
      await tester.pumpAndSettle();

      expect(
        states.where((state) => state.isLoading),
        isEmpty,
        reason: 'Save must not trigger the router loading redirect.',
      );
      expect(states.last.value?.design.templateId, ProfileTemplates.artJournal);
    },
  );
}

class _ProfileEntry extends StatelessWidget {
  const _ProfileEntry();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My ArtTaste'),
        leading: context.canPop()
            ? BackButton(onPressed: () => context.pop())
            : null,
      ),
      body: Center(
        child: FilledButton(
          onPressed: () => context.push('/profile/design'),
          child: const Text('Open design'),
        ),
      ),
    );
  }
}

class _HomeEntry extends StatelessWidget {
  const _HomeEntry();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: Center(
        child: FilledButton(
          onPressed: () => context.push('/profile'),
          child: const Text('Open profile'),
        ),
      ),
    );
  }
}

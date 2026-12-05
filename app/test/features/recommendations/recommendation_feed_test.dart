import 'dart:async';

import 'package:arttaste/app/theme.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/catalog/application/catalog_providers.dart';
import 'package:arttaste/features/catalog/domain/artwork.dart';
import 'package:arttaste/features/interactions/application/interaction_providers.dart';
import 'package:arttaste/features/interactions/domain/user_interaction.dart';
import 'package:arttaste/features/interactions/presentation/saved_screen.dart';
import 'package:arttaste/features/recommendations/application/recommendation_providers.dart';
import 'package:arttaste/features/recommendations/data/recommendation_repository.dart';
import 'package:arttaste/features/recommendations/domain/recommendation.dart';
import 'package:arttaste/features/recommendations/presentation/recommendation_feed_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/catalog_fixtures.dart';
import '../../helpers/fake_recommendation_interactions.dart';

void main() {
  late FakeRecommendationRepository recommendations;
  late FakeInteractionRepository interactions;
  late List<Artwork> artworks;

  setUp(() {
    recommendations = FakeRecommendationRepository();
    interactions = FakeInteractionRepository();
    artworks = [
      sampleArtwork(
        artworkId: 'met_1',
        title: 'Recommended Work',
        artist: 'Ada Example',
        imageUrl: null,
      ),
      sampleArtwork(
        artworkId: 'met_2',
        title: 'Second Work',
        artist: 'Bea Example',
        imageUrl: null,
      ),
    ];
  });

  tearDown(() async {
    await interactions.dispose();
  });

  Widget app({Widget? home}) {
    return ProviderScope(
      overrides: [
        authStateProvider.overrideWith(
          (ref) => Stream<AppUser?>.value(
            const AppUser(uid: 'alice', email: 'alice@example.com'),
          ),
        ),
        authControllerProvider.overrideWith(_NoopAuthController.new),
        recommendationRepositoryProvider.overrideWithValue(recommendations),
        interactionRepositoryProvider.overrideWithValue(interactions),
        artworkCatalogProvider.overrideWith(
          (ref) => Stream<List<Artwork>>.value(artworks),
        ),
      ],
      child: MaterialApp(
        theme: buildArtTasteTheme(),
        home: home ?? const RecommendationFeedScreen(),
      ),
    );
  }

  testWidgets('feed shows loading, then recommendation cards', (tester) async {
    recommendations.pending = Completer<List<Recommendation>>();
    await tester.pumpWidget(app());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    recommendations.pending!.complete([
      const Recommendation(
        artworkId: 'met_1',
        score: 0.9,
        matchedCategories: ['movements', 'colors'],
        explanation: 'Matches movement: baroque; color: warm',
        fallback: false,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Recommended Work'), findsOneWidget);
    expect(find.text('Ada Example'), findsOneWidget);
    expect(find.text('Matches movement: baroque; color: warm'), findsOneWidget);
    expect(find.text('PAINTING'), findsOneWidget);
    expect(find.byTooltip('My ArtTaste'), findsOneWidget);
    expect(find.byTooltip('My Preferences'), findsNothing);
    expect(find.byTooltip('Saved works'), findsNothing);
    expect(find.byTooltip('Sign out'), findsNothing);
  });

  testWidgets('feed renders an error and retry action', (tester) async {
    recommendations.error = const RecommendationFailure('Network unavailable.');
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('For You is temporarily unavailable.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    recommendations.error = null;
    recommendations.items = [
      const Recommendation(
        artworkId: 'met_1',
        score: 0.8,
        matchedCategories: ['movements'],
        explanation: 'Matches movement: baroque',
        fallback: false,
      ),
    ];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Recommended Work'), findsOneWidget);
    expect(recommendations.calls, greaterThanOrEqualTo(2));
  });

  testWidgets(
    'sponsored demo is first and no organic result still renders it',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      expect(find.text('The Wound'), findsOneWidget);
      expect(find.text('Tuana Atalay'), findsOneWidget);
      expect(find.text('SPONSORED'), findsOneWidget);
      expect(find.text('Nothing to recommend yet.'), findsNothing);
    },
  );

  testWidgets('tapping the ArtTaste title returns the feed to the top', (
    tester,
  ) async {
    artworks = [
      for (var index = 0; index < 18; index++)
        sampleArtwork(
          artworkId: 'met_$index',
          title: 'Long Feed Work $index',
          artistId: 'artist_$index',
          imageUrl: null,
        ),
    ];
    recommendations.items = [
      for (var index = 0; index < 18; index++)
        Recommendation(
          artworkId: 'met_$index',
          score: 1,
          matchedCategories: const ['artworkTypes'],
          explanation: 'Match',
          fallback: false,
        ),
    ];

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;
    await tester.drag(scrollable, const Offset(0, -700));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.pixels, greaterThan(0));

    await tester.tap(find.text('ARTTASTE'));
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
  });

  testWidgets('Hidden Gems provides an empty state without suitable works', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('HIDDEN GEMS'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('HIDDEN GEMS'), findsOneWidget);
    expect(find.textContaining('No hidden gems yet.'), findsOneWidget);
  });

  testWidgets('New to ArtTaste cards use the subtle discovery outline', (
    tester,
  ) async {
    artworks = [
      sampleArtwork(
        artworkId: 'commons_new',
        title: 'New Discovery',
        imageUrl: null,
        sourceType: 'wikimedia_commons',
        sourceMuseum: 'Wikimedia Commons',
      ),
    ];
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('New Discovery'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    final container = tester.widget<Container>(
      find.byKey(
        const ValueKey('discovery-outline-new_to_arttaste-commons_new'),
      ),
    );
    final decoration = container.decoration! as BoxDecoration;
    final border = decoration.border! as Border;
    expect(border.top.color, ArtTasteColors.newToArtTasteOutline);
    expect(border.top.width, closeTo(1.2, 0.01));
  });

  testWidgets('like, dislike, and save persist through the interaction repo', (
    tester,
  ) async {
    recommendations.items = [
      const Recommendation(
        artworkId: 'met_1',
        score: 0.9,
        matchedCategories: ['movements'],
        explanation: 'Matches movement: baroque',
        fallback: false,
      ),
    ];
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('like-met_1')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('like-met_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('like-met_1')));
    await tester.pumpAndSettle();
    expect(
      interactions.interactionFor('alice', 'met_1')?.reaction,
      InteractionReaction.like,
    );
    expect(interactions.reactionWrites, 1);
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('save-met_1')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('save-met_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-met_1')));
    await tester.pumpAndSettle();
    expect(interactions.interactionFor('alice', 'met_1')?.saved, isTrue);
    expect(interactions.saveWrites, 1);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('dislike-met_1')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('dislike-met_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dislike-met_1')));
    await tester.pumpAndSettle();
    expect(
      interactions.interactionFor('alice', 'met_1')?.reaction,
      InteractionReaction.dislike,
    );
    expect(recommendations.calls, 1);
  });

  testWidgets('saved screen resolves saved IDs and handles unavailable works', (
    tester,
  ) async {
    await interactions.setSaved(uid: 'alice', artworkId: 'met_1', saved: true);
    await interactions.setSaved(
      uid: 'alice',
      artworkId: 'met_missing',
      saved: true,
    );

    await tester.pumpWidget(app(home: const SavedScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Saved.'), findsNothing);
    expect(find.textContaining('1 saved works'), findsOneWidget);
    expect(find.textContaining('1 unavailable'), findsOneWidget);
    expect(find.text('Recommended Work'), findsOneWidget);
  });

  testWidgets('liked collection switches to liked artwork data', (
    tester,
  ) async {
    await interactions.setReaction(
      uid: 'alice',
      artworkId: 'met_1',
      reaction: InteractionReaction.like,
    );

    await tester.pumpWidget(app(home: const SavedScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Liked'));
    await tester.pumpAndSettle();

    expect(find.text('Recommended Work'), findsOneWidget);
    expect(find.textContaining('1 liked work'), findsOneWidget);
  });

  testWidgets('unsave removes the work from saved view', (tester) async {
    await interactions.setSaved(uid: 'alice', artworkId: 'met_1', saved: true);
    await tester.pumpWidget(app(home: const SavedScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save-met_1')));
    await tester.pumpAndSettle();

    expect(find.text('Nothing saved yet.'), findsOneWidget);
  });
}

class _NoopAuthController extends AuthController {
  @override
  Future<void> build() async {
    state = const AsyncData(null);
  }
}

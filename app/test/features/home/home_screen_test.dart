import 'dart:async';

import 'package:arttaste/app/theme.dart';
import 'package:arttaste/core/errors/auth_error_mapper.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/catalog/application/catalog_providers.dart';
import 'package:arttaste/features/catalog/domain/artwork.dart';
import 'package:arttaste/features/home/presentation/home_screen.dart';
import 'package:arttaste/features/recommendations/application/recommendation_providers.dart';
import 'package:arttaste/features/recommendations/domain/recommendation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('home does not render a stale sign-in error', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          artworkCatalogProvider.overrideWith(
            (ref) => Stream<List<Artwork>>.value(const []),
          ),
          recommendationFeedProvider.overrideWith(
            (ref) => Future<List<Recommendation>>.value(const []),
          ),
          authStateProvider.overrideWith(
            (ref) => Stream<AppUser?>.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
          authControllerProvider.overrideWith(_StaleSignInController.new),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Discover.'), findsOneWidget);
    expect(find.text('Email or password is incorrect.'), findsNothing);
  });

  testWidgets('catalog error replaces the spinner while recommendations load', (
    tester,
  ) async {
    final pendingRecommendations = Completer<List<Recommendation>>();
    addTearDown(() {
      if (!pendingRecommendations.isCompleted) {
        pendingRecommendations.complete(const []);
      }
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          artworkCatalogProvider.overrideWith(
            (ref) => Stream<List<Artwork>>.error(StateError('catalog offline')),
          ),
          recommendationFeedProvider.overrideWith(
            (ref) => pendingRecommendations.future,
          ),
          authStateProvider.overrideWith(
            (ref) => Stream<AppUser?>.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
          authControllerProvider.overrideWith(_StaleSignInController.new),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.text('The artwork catalog could not be loaded.'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}

class _StaleSignInController extends AuthController {
  @override
  Future<void> build() async {
    state = AsyncError(
      const AuthFailure('Email or password is incorrect.'),
      StackTrace.empty,
    );
  }
}

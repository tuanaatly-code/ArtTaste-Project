import 'dart:async';

import 'package:arttaste/app/theme.dart';
import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/catalog/application/catalog_providers.dart';
import 'package:arttaste/features/catalog/domain/artwork.dart';
import 'package:arttaste/features/catalog/presentation/artwork_detail_screen.dart';
import 'package:arttaste/features/catalog/presentation/catalog_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/catalog_fixtures.dart';
import '../../helpers/fake_catalog_repositories.dart';

void main() {
  testWidgets('catalog shows loading, data, and image fallback states', (
    tester,
  ) async {
    final catalog = StreamController<List<Artwork>>();
    addTearDown(catalog.close);

    await tester.pumpWidget(
      _app(
        catalog: catalog.stream,
        home: const CatalogScreen(),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    catalog.add([
      sampleArtwork(title: 'A Quiet Portrait', imageUrl: null),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('A Quiet Portrait'), findsOneWidget);
    expect(find.text('Ada Example'), findsOneWidget);
    expect(find.text('PAINTING'), findsOneWidget);
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
  });

  testWidgets('catalog shows an error and retry action', (tester) async {
    await tester.pumpWidget(
      _app(
        catalog: Stream.error(StateError('offline')),
        home: const CatalogScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('The collection could not be loaded.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('catalog shows an empty state', (tester) async {
    await tester.pumpWidget(
      _app(
        catalog: Stream.value(const []),
        home: const CatalogScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No artworks are available yet.'), findsOneWidget);
  });

  testWidgets('tapping an artwork invokes the open-detail action', (
    tester,
  ) async {
    String? tappedId;

    await tester.pumpWidget(
      _app(
        catalog: Stream.value([
          sampleArtwork(title: 'A Quiet Portrait', imageUrl: null),
        ]),
        home: CatalogScreen(
          onArtworkTap: (artwork) => tappedId = artwork.artworkId,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('A Quiet Portrait'));
    await tester.pump();

    expect(tappedId, 'met_1001');
  });

  testWidgets('detail renders catalog metadata and resolved artist', (
    tester,
  ) async {
    final artwork = sampleArtwork(
      artworkId: 'met_1001',
      title: 'A Quiet Portrait',
      artist: 'Museum Label',
      imageUrl: null,
    );
    final artist = sampleArtist(
      artistId: 'artist_ada_example',
      name: 'Resolved Artist',
      biography: 'A painter of quiet interiors.',
    );
    final artworkRepository = FakeArtworkRepository()..artwork = artwork;
    final artistRepository = FakeArtistRepository()..artist = artist;
    addTearDown(artworkRepository.dispose);
    addTearDown(artistRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
          artworkRepositoryProvider.overrideWithValue(artworkRepository),
          artistRepositoryProvider.overrideWithValue(artistRepository),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const ArtworkDetailScreen(artworkId: 'met_1001'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('A Quiet Portrait'), findsOneWidget);
    expect(find.text('Resolved Artist'), findsOneWidget);
    expect(find.text('A painter of quiet interiors.'), findsOneWidget);
    expect(find.text('1889'), findsOneWidget);
    expect(find.text('Impressionism'), findsOneWidget);
    expect(find.text('Painting'), findsOneWidget);
    expect(find.text('19th Century'), findsOneWidget);
    expect(find.text('Warm'), findsOneWidget);
    expect(find.text('Portrait'), findsOneWidget);
    expect(find.text('The Metropolitan Museum of Art'), findsWidgets);
    expect(find.text('Gift of a Collector'), findsOneWidget);
    expect(find.text('CC0 · Public domain'), findsOneWidget);
    expect(find.text('https://www.metmuseum.org/art/collection/search/1001'), findsOneWidget);
    expect(find.text('Description'), findsNothing);
  });

  testWidgets('detail shows Commons attribution, license, and modification notice', (
    tester,
  ) async {
    final artwork = sampleArtwork(
      imageUrl: null,
      sourceType: 'wikimedia_commons',
      sourceImageUrl:
          'https://upload.wikimedia.org/wikipedia/commons/example.jpg',
      sourceUrl: 'https://commons.wikimedia.org/wiki/File:Example.jpg',
      sourceMuseum: 'Wikimedia Commons',
      creditLine: 'Example Artist / Wikimedia Commons',
      license: 'CC BY-SA 4.0',
      licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
      isPublicDomain: false,
      attribution: 'Example Artist, CC BY-SA 4.0, via Wikimedia Commons',
      sourceFileId: 'File:Example.jpg',
      imageModified: true,
      shareAlike: true,
    );
    final artworkRepository = FakeArtworkRepository()..artwork = artwork;
    final artistRepository = FakeArtistRepository();
    addTearDown(artworkRepository.dispose);
    addTearDown(artistRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
          artworkRepositoryProvider.overrideWithValue(artworkRepository),
          artistRepositoryProvider.overrideWithValue(artistRepository),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const ArtworkDetailScreen(artworkId: 'met_1001'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('IMAGE CREDIT'), findsOneWidget);
    expect(
      find.text('Example Artist, CC BY-SA 4.0, via Wikimedia Commons'),
      findsOneWidget,
    );
    expect(find.text('Wikimedia Commons'), findsWidgets);
    expect(
      find.text('https://commons.wikimedia.org/wiki/File:Example.jpg'),
      findsOneWidget,
    );
    expect(
      find.text('https://creativecommons.org/licenses/by-sa/4.0/'),
      findsOneWidget,
    );
    expect(
      find.text('This image was modified for display.'),
      findsOneWidget,
    );
  });

  testWidgets('legacy Met detail hides the optional attribution section', (
    tester,
  ) async {
    final artworkRepository = FakeArtworkRepository()
      ..artwork = sampleArtwork(imageUrl: null);
    final artistRepository = FakeArtistRepository();
    addTearDown(artworkRepository.dispose);
    addTearDown(artistRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
          artworkRepositoryProvider.overrideWithValue(artworkRepository),
          artistRepositoryProvider.overrideWithValue(artistRepository),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const ArtworkDetailScreen(artworkId: 'met_1001'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('IMAGE CREDIT'), findsNothing);
  });

  testWidgets('detail falls back to the museum label when no artist resolves', (
    tester,
  ) async {
    final artworkRepository = FakeArtworkRepository()
      ..artwork = sampleArtwork(
        artist: 'Museum Label',
        imageUrl: null,
      );
    final artistRepository = FakeArtistRepository();
    addTearDown(artworkRepository.dispose);
    addTearDown(artistRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(uid: 'ada', email: 'ada@example.com'),
            ),
          ),
          artworkRepositoryProvider.overrideWithValue(artworkRepository),
          artistRepositoryProvider.overrideWithValue(artistRepository),
        ],
        child: MaterialApp(
          theme: buildArtTasteTheme(),
          home: const ArtworkDetailScreen(artworkId: 'met_1001'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Museum Label'), findsOneWidget);
    expect(find.text('Artwork not found.'), findsNothing);
  });
}

Widget _app({
  required Stream<List<Artwork>> catalog,
  required Widget home,
}) {
  final overrides = [
    artworkCatalogProvider.overrideWith((ref) => catalog),
    authStateProvider.overrideWith(
      (ref) => Stream.value(const AppUser(uid: 'ada', email: 'ada@example.com')),
    ),
    authControllerProvider.overrideWith(_NoopAuthController.new),
  ];

  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(theme: buildArtTasteTheme(), home: home),
  );
}

class _NoopAuthController extends AuthController {
  @override
  Future<void> build() async {
    state = const AsyncData(null);
  }
}

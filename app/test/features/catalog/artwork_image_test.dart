import 'package:arttaste/features/catalog/presentation/artwork_image.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('artwork network images send the R2-compatible User-Agent', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ArtworkImage(imageUrl: 'https://images.example.test/artwork.jpg'),
      ),
    );

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );

    expect(image.httpHeaders, artworkImageHeaders);
    expect(
      image.httpHeaders?['User-Agent'],
      'ArtTaste/1.0 (art discovery app)',
    );
    expect(image.httpHeaders?.containsKey('AIC-User-Agent'), isFalse);
  });

  testWidgets('AIC IIIF images send both required headers', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ArtworkImage(
          imageUrl:
              'https://www.artic.edu/iiif/2/example/full/843,/0/default.jpg',
        ),
      ),
    );

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(image.httpHeaders?['User-Agent'], artworkImageUserAgent);
    expect(image.httpHeaders?['AIC-User-Agent'], artworkAicUserAgent);
  });

  test('AIC headers are scoped to the exact AIC IIIF path', () {
    expect(
      artworkHeadersFor(
        'https://www.artic.edu/iiif/2/example/full/843,/0/default.jpg',
      ).containsKey('AIC-User-Agent'),
      isTrue,
    );
    expect(
      artworkHeadersFor(
        'https://images.metmuseum.org/CRDImages/ep/original/example.jpg',
      ).containsKey('AIC-User-Agent'),
      isFalse,
    );
    expect(
      artworkHeadersFor(
        'https://upload.wikimedia.org/wikipedia/commons/example.jpg',
      ).containsKey('AIC-User-Agent'),
      isFalse,
    );
    expect(
      artworkHeadersFor(
        'https://www.artic.edu.evil.example/iiif/2/example/full/843,/0/default.jpg',
      ).containsKey('AIC-User-Agent'),
      isFalse,
    );
  });

  testWidgets('bounded thumbnails pass a memory cache width', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ArtworkImage(
          imageUrl: 'https://images.example.test/artwork.jpg',
          memCacheWidth: 320,
        ),
      ),
    );

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(image.memCacheWidth, 320);
  });

  testWidgets('artwork image keeps the existing empty fallback', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ArtworkImage(imageUrl: '  ')),
    );

    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
  });

  testWidgets('portrait, landscape, and square slots use contain without crop', (
    tester,
  ) async {
    const slots = <Size>[
      Size(104, 128),
      Size(240, 120),
      Size(160, 160),
    ];

    for (final slot in slots) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: slot.width,
              height: slot.height,
              child: const ArtworkImage(
                imageUrl: 'https://images.example.test/artwork.jpg',
              ),
            ),
          ),
        ),
      );

      final image = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(image.fit, BoxFit.contain);
    }
  });
}

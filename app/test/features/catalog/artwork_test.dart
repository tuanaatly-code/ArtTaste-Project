import 'package:arttaste/features/catalog/domain/artwork.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/catalog_fixtures.dart';

void main() {
  test('parses the complete artwork schema and uses the document ID', () {
    final artwork = Artwork.fromMap(
      artworkData(title: 'Portrait of a Bearded Man'),
      documentId: 'met_document_id',
    );

    expect(artwork.artworkId, 'met_document_id');
    expect(artwork.title, 'Portrait of a Bearded Man');
    expect(artwork.artist, 'Ada Example');
    expect(artwork.artistId, 'artist_ada_example');
    expect(artwork.imageUrl, 'https://images.metmuseum.org/example.jpg');
    expect(artwork.description, isNull);
    expect(artwork.creationDate, '1889');
    expect(artwork.artMovement, 'impressionism');
    expect(artwork.artworkType, 'painting');
    expect(artwork.colors, ['warm', 'neutral']);
    expect(artwork.themes, ['portrait']);
    expect(artwork.historicalPeriod, '19th_century');
    expect(artwork.sourceMuseum, 'The Metropolitan Museum of Art');
    expect(artwork.sourceUrl, contains('metmuseum.org'));
    expect(artwork.creditLine, 'Gift of a Collector');
    expect(artwork.license, 'CC0');
    expect(artwork.isPublicDomain, isTrue);
    expect(artwork.sourceArtistId, '161974');
    expect(artwork.sourceArtistRole, 'Artist');
    expect(artwork.schemaVersion, 1);
    expect(artwork.createdAt, DateTime.utc(2026, 1, 1));
    expect(artwork.updatedAt, DateTime.utc(2026, 1, 1));
  });

  test('parses R2 delivery URL and preserves source image provenance', () {
    final artwork = Artwork.fromMap(
      artworkData(
        imageUrl: 'https://images.example.r2.dev/artworks/met_1001.jpg',
        sourceImageUrl:
            'https://images.metmuseum.org/CRDImages/ep/original/example.jpg',
      ),
      documentId: 'met_1001',
    );

    expect(
      Uri.parse(artwork.imageUrl!),
      Uri.parse('https://images.example.r2.dev/artworks/met_1001.jpg'),
    );
    expect(
      artwork.sourceImageUrl,
      'https://images.metmuseum.org/CRDImages/ep/original/example.jpg',
    );
  });

  test('allows legacy artwork records without sourceImageUrl', () {
    final artwork = Artwork.fromMap(artworkData(), documentId: 'met_1001');

    expect(artwork.sourceImageUrl, isNull);
  });

  test('parses Commons provenance and license metadata', () {
    final artwork = Artwork.fromMap(
      artworkData(
        imageUrl: 'https://images.example.r2.dev/artworks/met_1001.jpg',
        sourceImageUrl:
            'https://upload.wikimedia.org/wikipedia/commons/example.jpg',
        sourceType: 'wikimedia_commons',
        licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
        attribution: 'Example Artist, CC BY-SA 4.0, via Wikimedia Commons',
        sourceFileId: 'File:Example.jpg',
        redistributionAllowed: true,
        commercialUseAllowed: true,
        shareAlike: true,
        imageModified: false,
      ),
      documentId: 'met_1001',
    );

    expect(artwork.sourceType, 'wikimedia_commons');
    expect(artwork.licenseUrl, 'https://creativecommons.org/licenses/by-sa/4.0/');
    expect(artwork.attribution, contains('Example Artist'));
    expect(artwork.sourceFileId, 'File:Example.jpg');
    expect(artwork.redistributionAllowed, isTrue);
    expect(artwork.commercialUseAllowed, isTrue);
    expect(artwork.shareAlike, isTrue);
    expect(artwork.imageModified, isFalse);
  });

  test('allows legacy Met records without new provenance fields', () {
    final artwork = Artwork.fromMap(artworkData(), documentId: 'met_1001');

    expect(artwork.sourceType, isNull);
    expect(artwork.licenseUrl, isNull);
    expect(artwork.attribution, isNull);
    expect(artwork.shareAlike, isNull);
  });

  test('preserves nullable artwork fields as null', () {
    final artwork = Artwork.fromMap(
      artworkData(
        description: null,
        creationDate: null,
        artMovement: null,
        historicalPeriod: null,
        creditLine: null,
        imageUrl: null,
      ),
      documentId: 'met_1001',
    );

    expect(artwork.description, isNull);
    expect(artwork.creationDate, isNull);
    expect(artwork.artMovement, isNull);
    expect(artwork.historicalPeriod, isNull);
    expect(artwork.creditLine, isNull);
    expect(artwork.imageUrl, isNull);
  });

  test('rejects malformed required artwork fields', () {
    final data = artworkData()..remove('title');

    expect(
      () => Artwork.fromMap(data, documentId: 'met_1001'),
      throwsA(isA<FormatException>()),
    );
  });

  test('round-trips through the domain map', () {
    final artwork = sampleArtwork();
    final parsed = Artwork.fromMap(artwork.toMap());

    expect(parsed.artworkId, artwork.artworkId);
    expect(parsed.title, artwork.title);
    expect(parsed.colors, artwork.colors);
    expect(parsed.createdAt, artwork.createdAt);
  });
}

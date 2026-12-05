import 'package:arttaste/features/catalog/domain/artist.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/catalog_fixtures.dart';

void main() {
  test('parses artist fields and uses the document ID', () {
    final artist = Artist.fromMap(
      artistData(name: 'Frans Hals'),
      documentId: 'artist_frans_hals',
    );

    expect(artist.artistId, 'artist_frans_hals');
    expect(artist.name, 'Frans Hals');
    expect(artist.biography, contains('quiet interiors'));
    expect(artist.imageUrl, isNull);
    expect(artist.website, isNull);
    expect(artist.artistType, 'individual');
    expect(artist.sourceArtistId, '161974');
    expect(artist.schemaVersion, 1);
    expect(artist.createdAt, DateTime.utc(2026, 1, 1));
  });

  test('preserves nullable artist fields as null', () {
    final artist = Artist.fromMap(
      artistData(biography: null),
      documentId: 'artist_ada_example',
    );

    expect(artist.biography, isNull);
    expect(artist.imageUrl, isNull);
    expect(artist.website, isNull);
  });

  test('rejects malformed required artist fields', () {
    final data = artistData()..remove('name');

    expect(
      () => Artist.fromMap(data, documentId: 'artist_ada_example'),
      throwsA(isA<FormatException>()),
    );
  });

  test('round-trips through the domain map', () {
    final artist = sampleArtist();
    final parsed = Artist.fromMap(artist.toMap());

    expect(parsed.artistId, artist.artistId);
    expect(parsed.name, artist.name);
    expect(parsed.biography, artist.biography);
  });
}

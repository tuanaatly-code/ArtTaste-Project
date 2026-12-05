import 'package:arttaste/features/catalog/data/artist_repository.dart';
import 'package:arttaste/features/catalog/data/artwork_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/catalog_fixtures.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreArtworkRepository artworkRepository;
  late FirestoreArtistRepository artistRepository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    artworkRepository = FirestoreArtworkRepository(firestore: firestore);
    artistRepository = FirestoreArtistRepository(firestore: firestore);
  });

  test('reads valid artworks sorted by title and skips malformed records', () async {
    await firestore.collection('artworks').doc('met_2').set(
      artworkData(artworkId: 'met_2', title: 'Zebra'),
    );
    await firestore.collection('artworks').doc('met_1').set(
      artworkData(artworkId: 'met_1', title: 'Apple'),
    );
    await firestore.collection('artworks').doc('met_bad').set({
      'artworkId': 'met_bad',
      'title': 'Missing required fields',
    });

    final artworks = await artworkRepository.watchArtworks().first;

    expect(artworks.map((artwork) => artwork.artworkId), ['met_1', 'met_2']);
    expect(artworks.map((artwork) => artwork.title), ['Apple', 'Zebra']);
  });

  test('returns null for a missing individual artwork', () async {
    expect(
      await artworkRepository.watchArtwork('met_missing').first,
      isNull,
    );
  });

  test('returns null for a malformed individual artwork', () async {
    await firestore.collection('artworks').doc('met_bad').set({
      'artworkId': 'met_bad',
      'title': 'Missing required fields',
    });

    expect(await artworkRepository.watchArtwork('met_bad').first, isNull);
  });

  test('reads a valid individual artwork using the document ID', () async {
    await firestore.collection('artworks').doc('met_1').set(
      artworkData(artworkId: 'met_ignored', title: 'Apple'),
    );

    final artwork = await artworkRepository.watchArtwork('met_1').first;

    expect(artwork?.artworkId, 'met_1');
    expect(artwork?.title, 'Apple');
  });

  test('reads valid artists sorted by name and skips malformed records', () async {
    await firestore.collection('artists').doc('artist_b').set(
      artistData(artistId: 'artist_b', name: 'Bea'),
    );
    await firestore.collection('artists').doc('artist_a').set(
      artistData(artistId: 'artist_a', name: 'Ada'),
    );
    await firestore.collection('artists').doc('artist_bad').set({
      'artistId': 'artist_bad',
      'name': 'Malformed',
    });

    final artists = await artistRepository.watchArtists().first;

    expect(artists.map((artist) => artist.artistId), ['artist_a', 'artist_b']);
    expect(artists.map((artist) => artist.name), ['Ada', 'Bea']);
  });

  test('returns null for a missing or malformed individual artist', () async {
    expect(await artistRepository.watchArtist('artist_missing').first, isNull);

    await firestore.collection('artists').doc('artist_bad').set({
      'artistId': 'artist_bad',
      'name': 'Malformed',
    });
    expect(await artistRepository.watchArtist('artist_bad').first, isNull);
  });
}

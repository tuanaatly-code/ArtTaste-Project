import 'dart:async';

import 'package:arttaste/features/catalog/data/artist_repository.dart';
import 'package:arttaste/features/catalog/data/artwork_repository.dart';
import 'package:arttaste/features/catalog/domain/artist.dart';
import 'package:arttaste/features/catalog/domain/artwork.dart';

class FakeArtworkRepository implements ArtworkRepository {
  final _catalog = StreamController<List<Artwork>>.broadcast();
  final _artwork = StreamController<Artwork?>.broadcast();

  List<Artwork> catalog = const [];
  Artwork? artwork;
  bool delay = false;
  Object? catalogError;
  Object? artworkError;

  @override
  Stream<List<Artwork>> watchArtworks() async* {
    if (catalogError case final error?) {
      throw error;
    }
    if (!delay) {
      yield catalog;
    }
    yield* _catalog.stream;
  }

  @override
  Stream<Artwork?> watchArtwork(String artworkId) async* {
    if (artworkError case final error?) {
      throw error;
    }
    if (!delay) {
      yield artwork;
    }
    yield* _artwork.stream;
  }

  void emitCatalog(List<Artwork> artworks) => _catalog.add(artworks);

  void emitArtwork(Artwork? value) => _artwork.add(value);

  Future<void> dispose() async {
    await _catalog.close();
    await _artwork.close();
  }
}

class FakeArtistRepository implements ArtistRepository {
  final _catalog = StreamController<List<Artist>>.broadcast();
  final _artist = StreamController<Artist?>.broadcast();

  List<Artist> catalog = const [];
  Artist? artist;
  bool delay = false;
  Object? catalogError;
  Object? artistError;

  @override
  Stream<List<Artist>> watchArtists() async* {
    if (catalogError case final error?) {
      throw error;
    }
    if (!delay) {
      yield catalog;
    }
    yield* _catalog.stream;
  }

  @override
  Stream<Artist?> watchArtist(String artistId) async* {
    if (artistError case final error?) {
      throw error;
    }
    if (!delay) {
      yield artist;
    }
    yield* _artist.stream;
  }

  void emitCatalog(List<Artist> artists) => _catalog.add(artists);

  void emitArtist(Artist? value) => _artist.add(value);

  Future<void> dispose() async {
    await _catalog.close();
    await _artist.close();
  }
}

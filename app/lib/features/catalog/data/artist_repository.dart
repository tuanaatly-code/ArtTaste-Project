import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../domain/artist.dart';

abstract interface class ArtistRepository {
  Stream<List<Artist>> watchArtists();

  Stream<Artist?> watchArtist(String artistId);
}

class FirestoreArtistRepository implements ArtistRepository {
  FirestoreArtistRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<List<Artist>> watchArtists() {
    return _firestore.collection('artists').snapshots().map((snapshot) {
      final artists = <Artist>[];
      for (final document in snapshot.docs) {
        try {
          artists.add(Artist.fromFirestore(document));
        } on FormatException catch (error) {
          debugPrint('Skipping malformed artist ${document.id}: $error');
        }
      }
      artists.sort((left, right) => left.name.compareTo(right.name));
      return List<Artist>.unmodifiable(artists);
    });
  }

  @override
  Stream<Artist?> watchArtist(String artistId) {
    return _firestore.collection('artists').doc(artistId).snapshots().map((
      document,
    ) {
      if (!document.exists) {
        return null;
      }
      try {
        return Artist.fromFirestore(document);
      } on FormatException catch (error) {
        debugPrint('Skipping malformed artist $artistId: $error');
        return null;
      }
    });
  }
}

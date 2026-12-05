import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../domain/artwork.dart';

abstract interface class ArtworkRepository {
  Stream<List<Artwork>> watchArtworks();

  Stream<Artwork?> watchArtwork(String artworkId);
}

class FirestoreArtworkRepository implements ArtworkRepository {
  FirestoreArtworkRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<List<Artwork>> watchArtworks() {
    return _firestore.collection('artworks').snapshots().map((snapshot) {
      final artworks = <Artwork>[];
      for (final document in snapshot.docs) {
        try {
          artworks.add(Artwork.fromFirestore(document));
        } on FormatException catch (error) {
          debugPrint('Skipping malformed artwork ${document.id}: $error');
        }
      }
      artworks.sort((left, right) => left.title.compareTo(right.title));
      return List<Artwork>.unmodifiable(artworks);
    });
  }

  @override
  Stream<Artwork?> watchArtwork(String artworkId) {
    return _firestore.collection('artworks').doc(artworkId).snapshots().map((
      document,
    ) {
      if (!document.exists) {
        return null;
      }
      try {
        return Artwork.fromFirestore(document);
      } on FormatException catch (error) {
        debugPrint('Skipping malformed artwork $artworkId: $error');
        return null;
      }
    });
  }
}

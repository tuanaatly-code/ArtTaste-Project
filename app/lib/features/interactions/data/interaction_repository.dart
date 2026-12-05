import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../domain/user_interaction.dart';

abstract interface class InteractionRepository {
  Stream<UserInteraction?> watchInteraction(String uid, String artworkId);

  Stream<List<UserInteraction>> watchSaved(String uid);

  Stream<List<UserInteraction>> watchLiked(String uid);

  Future<int> countSaved(String uid);

  Future<int> countLiked(String uid);

  Stream<Set<String>> watchDislikedIds(String uid);

  Future<void> setReaction({
    required String uid,
    required String artworkId,
    required InteractionReaction? reaction,
  });

  Future<void> setSaved({
    required String uid,
    required String artworkId,
    required bool saved,
  });
}

class FirestoreInteractionRepository implements InteractionRepository {
  FirestoreInteractionRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _document(
    String uid,
    String artworkId,
  ) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('interactions')
        .doc(artworkId);
  }

  @override
  Stream<UserInteraction?> watchInteraction(String uid, String artworkId) {
    return _document(uid, artworkId).snapshots().map((document) {
      final data = document.data();
      if (!document.exists || data == null) return null;
      try {
        return UserInteraction.fromMap(data, artworkId: artworkId);
      } on FormatException catch (error) {
        debugPrint('Skipping malformed interaction $artworkId: $error');
        return null;
      }
    });
  }

  @override
  Stream<List<UserInteraction>> watchSaved(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('interactions')
        .where('saved', isEqualTo: true)
        .snapshots()
        .map(_toInteractions);
  }

  List<UserInteraction> _toInteractions(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final interactions = <UserInteraction>[];
    for (final document in snapshot.docs) {
      try {
        interactions.add(
          UserInteraction.fromMap(document.data(), artworkId: document.id),
        );
      } on FormatException catch (error) {
        debugPrint(
          'Skipping malformed interaction ${document.id}: $error',
        );
      }
    }
    interactions.sort((left, right) {
      final leftDate = left.updatedAt;
      final rightDate = right.updatedAt;
      if (leftDate == null && rightDate == null) {
        return left.artworkId.compareTo(right.artworkId);
      }
      if (leftDate == null) return 1;
      if (rightDate == null) return -1;
      return rightDate.compareTo(leftDate);
    });
    return List<UserInteraction>.unmodifiable(interactions);
  }

  @override
  Stream<List<UserInteraction>> watchLiked(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('interactions')
        .where('reaction', isEqualTo: InteractionReaction.like.name)
        .snapshots()
        .map(_toInteractions);
  }

  @override
  Future<int> countSaved(String uid) async {
    final aggregate = await _firestore
        .collection('users')
        .doc(uid)
        .collection('interactions')
        .where('saved', isEqualTo: true)
        .count()
        .get();
    return aggregate.count ?? 0;
  }

  @override
  Future<int> countLiked(String uid) async {
    final aggregate = await _firestore
        .collection('users')
        .doc(uid)
        .collection('interactions')
        .where('reaction', isEqualTo: InteractionReaction.like.name)
        .count()
        .get();
    return aggregate.count ?? 0;
  }

  @override
  Stream<Set<String>> watchDislikedIds(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('interactions')
        .where('reaction', isEqualTo: InteractionReaction.dislike.name)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((document) => document.id)
              .toSet(),
        );
  }

  @override
  Future<void> setReaction({
    required String uid,
    required String artworkId,
    required InteractionReaction? reaction,
  }) {
    final reference = _document(uid, artworkId);
    return _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) {
        transaction.set(reference, {
          'artworkId': artworkId,
          'reaction': reaction?.name,
          'saved': false,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        transaction.update(reference, {
          'reaction': reaction?.name,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  @override
  Future<void> setSaved({
    required String uid,
    required String artworkId,
    required bool saved,
  }) {
    final reference = _document(uid, artworkId);
    return _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) {
        transaction.set(reference, {
          'artworkId': artworkId,
          'reaction': null,
          'saved': saved,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        transaction.update(reference, {
          'saved': saved,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }
}

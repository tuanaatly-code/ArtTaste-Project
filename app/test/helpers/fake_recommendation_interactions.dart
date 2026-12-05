import 'dart:async';

import 'package:arttaste/features/interactions/data/interaction_repository.dart';
import 'package:arttaste/features/interactions/domain/user_interaction.dart';
import 'package:arttaste/features/recommendations/data/recommendation_repository.dart';
import 'package:arttaste/features/recommendations/domain/recommendation.dart';

class FakeRecommendationRepository implements RecommendationRepository {
  List<Recommendation> items = const [];
  Object? error;
  Completer<List<Recommendation>>? pending;
  int calls = 0;

  @override
  Future<List<Recommendation>> fetchRecommendations({int limit = 20}) {
    calls++;
    if (error case final failure?) {
      return Future.error(failure);
    }
    if (pending case final completer?) {
      return completer.future;
    }
    return Future.value(items);
  }
}

class FakeInteractionRepository implements InteractionRepository {
  final Map<String, UserInteraction> _interactions = {};
  final Map<String, StreamController<UserInteraction?>> _controllers = {};
  final StreamController<List<UserInteraction>> _savedController =
      StreamController<List<UserInteraction>>.broadcast();

  int reactionWrites = 0;
  int saveWrites = 0;

  @override
  Stream<UserInteraction?> watchInteraction(String uid, String artworkId) async* {
    final key = _key(uid, artworkId);
    yield _interactions[key];
    yield* _controller(key).stream;
  }

  @override
  Stream<List<UserInteraction>> watchSaved(String uid) async* {
    yield _savedFor(uid);
    yield* _savedController.stream;
  }

  @override
  Stream<List<UserInteraction>> watchLiked(String uid) async* {
    yield _likedFor(uid);
    yield* _savedController.stream.map((_) => _likedFor(uid));
  }

  @override
  Future<int> countSaved(String uid) async => _savedFor(uid).length;

  @override
  Future<int> countLiked(String uid) async => _likedFor(uid).length;

  @override
  Stream<Set<String>> watchDislikedIds(String uid) async* {
    yield _dislikedFor(uid);
    yield* _savedController.stream.map((_) => _dislikedFor(uid));
  }

  @override
  Future<void> setReaction({
    required String uid,
    required String artworkId,
    required InteractionReaction? reaction,
  }) async {
    reactionWrites++;
    final key = _key(uid, artworkId);
    final current = _interactions[key];
    final next = UserInteraction(
      artworkId: artworkId,
      reaction: reaction,
      saved: current?.saved ?? false,
      createdAt: current?.createdAt ?? DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
    );
    _interactions[key] = next;
    _controller(key).add(next);
    _savedController.add(_savedFor(uid));
  }

  @override
  Future<void> setSaved({
    required String uid,
    required String artworkId,
    required bool saved,
  }) async {
    saveWrites++;
    final key = _key(uid, artworkId);
    final current = _interactions[key];
    final next = UserInteraction(
      artworkId: artworkId,
      reaction: current?.reaction,
      saved: saved,
      createdAt: current?.createdAt ?? DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 3),
    );
    _interactions[key] = next;
    _controller(key).add(next);
    _savedController.add(_savedFor(uid));
  }

  UserInteraction? interactionFor(String uid, String artworkId) {
    return _interactions[_key(uid, artworkId)];
  }

  List<UserInteraction> _savedFor(String uid) {
    final prefix = '$uid/';
    return _interactions.entries
        .where((entry) => entry.key.startsWith(prefix) && entry.value.saved)
        .map((entry) => entry.value)
        .toList();
  }

  List<UserInteraction> _likedFor(String uid) {
    final prefix = '$uid/';
    return _interactions.entries
        .where(
          (entry) =>
              entry.key.startsWith(prefix) &&
              entry.value.reaction == InteractionReaction.like,
        )
        .map((entry) => entry.value)
        .toList();
  }

  Set<String> _dislikedFor(String uid) {
    final prefix = '$uid/';
    return _interactions.entries
        .where(
          (entry) =>
              entry.key.startsWith(prefix) &&
              entry.value.reaction == InteractionReaction.dislike,
        )
        .map((entry) => entry.value.artworkId)
        .toSet();
  }

  StreamController<UserInteraction?> _controller(String key) {
    return _controllers.putIfAbsent(
      key,
      () => StreamController<UserInteraction?>.broadcast(),
    );
  }

  String _key(String uid, String artworkId) => '$uid/$artworkId';

  Future<void> dispose() async {
    for (final controller in _controllers.values) {
      await controller.close();
    }
    await _savedController.close();
  }
}

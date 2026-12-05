import 'package:cloud_firestore/cloud_firestore.dart';

enum InteractionReaction { like, dislike }

class UserInteraction {
  const UserInteraction({
    required this.artworkId,
    required this.reaction,
    required this.saved,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserInteraction.fromMap(
    Map<String, Object?> data, {
    required String artworkId,
  }) {
    final reactionValue = data['reaction'];
    final saved = data['saved'];
    if (saved is! bool) {
      throw const FormatException('Interaction saved state is invalid');
    }
    final reaction = switch (reactionValue) {
      'like' => InteractionReaction.like,
      'dislike' => InteractionReaction.dislike,
      null => null,
      _ => throw const FormatException('Interaction reaction is invalid'),
    };
    final storedArtworkId = data['artworkId'];
    return UserInteraction(
      artworkId: storedArtworkId is String && storedArtworkId.isNotEmpty
          ? storedArtworkId
          : artworkId,
      reaction: reaction,
      saved: saved,
      createdAt: _date(data['createdAt']),
      updatedAt: _date(data['updatedAt']),
    );
  }

  final String artworkId;
  final InteractionReaction? reaction;
  final bool saved;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static DateTime? _date(Object? value) {
    if (value is Timestamp) return value.toDate().toUtc();
    if (value is DateTime) return value.toUtc();
    return null;
  }
}

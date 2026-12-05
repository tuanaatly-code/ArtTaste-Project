import 'package:arttaste/features/interactions/data/interaction_repository.dart';
import 'package:arttaste/features/interactions/domain/user_interaction.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreInteractionRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirestoreInteractionRepository(firestore: firestore);
  });

  test('creates one owner-scoped interaction and keeps save independent', () async {
    await repository.setReaction(
      uid: 'alice',
      artworkId: 'met_1',
      reaction: InteractionReaction.like,
    );
    await repository.setSaved(uid: 'alice', artworkId: 'met_1', saved: true);

    final document = await firestore
        .collection('users')
        .doc('alice')
        .collection('interactions')
        .doc('met_1')
        .get();
    final interaction = UserInteraction.fromMap(
      document.data()!,
      artworkId: 'met_1',
    );

    expect(interaction.reaction, InteractionReaction.like);
    expect(interaction.saved, isTrue);
    expect(interaction.createdAt, isNotNull);
    expect(interaction.updatedAt, isNotNull);
    expect(
      (await firestore
              .collection('users')
              .doc('alice')
              .collection('interactions')
              .get())
          .docs
          .length,
      1,
    );
  });

  test('dislike replaces like and unsave preserves reaction', () async {
    await repository.setReaction(
      uid: 'alice',
      artworkId: 'met_1',
      reaction: InteractionReaction.like,
    );
    await repository.setSaved(uid: 'alice', artworkId: 'met_1', saved: true);
    await repository.setReaction(
      uid: 'alice',
      artworkId: 'met_1',
      reaction: InteractionReaction.dislike,
    );
    await repository.setSaved(uid: 'alice', artworkId: 'met_1', saved: false);

    final document = await firestore
        .collection('users')
        .doc('alice')
        .collection('interactions')
        .doc('met_1')
        .get();
    final interaction = UserInteraction.fromMap(
      document.data()!,
      artworkId: 'met_1',
    );

    expect(interaction.reaction, InteractionReaction.dislike);
    expect(interaction.saved, isFalse);
  });

  test('repeated identical reactions are idempotent', () async {
    for (var index = 0; index < 3; index++) {
      await repository.setReaction(
        uid: 'alice',
        artworkId: 'met_1',
        reaction: InteractionReaction.like,
      );
    }

    final docs = await firestore
        .collection('users')
        .doc('alice')
        .collection('interactions')
        .get();
    expect(docs.docs.length, 1);
    expect(docs.docs.single.data()['reaction'], 'like');
  });

  test('watchSaved returns only saved interactions for the owner', () async {
    await repository.setReaction(
      uid: 'alice',
      artworkId: 'met_1',
      reaction: InteractionReaction.like,
    );
    await repository.setSaved(uid: 'alice', artworkId: 'met_1', saved: true);
    await repository.setReaction(
      uid: 'alice',
      artworkId: 'met_2',
      reaction: InteractionReaction.like,
    );

    final saved = await repository.watchSaved('alice').first;

    expect(saved.map((interaction) => interaction.artworkId), ['met_1']);
  });

  test('unsaving through the repository does not delete the document', () async {
    await repository.setReaction(
      uid: 'alice',
      artworkId: 'met_1',
      reaction: InteractionReaction.like,
    );
    await repository.setSaved(uid: 'alice', artworkId: 'met_1', saved: true);
    await repository.setSaved(uid: 'alice', artworkId: 'met_1', saved: false);

    final document = await firestore
        .collection('users')
        .doc('alice')
        .collection('interactions')
        .doc('met_1')
        .get();
    expect(document.exists, isTrue);
    expect(document.data()!['saved'], isFalse);
    expect(document.data()!['reaction'], 'like');
  });
}

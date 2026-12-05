import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/async/first_event_timeout.dart';
import '../../auth/application/auth_providers.dart';
import '../data/interaction_repository.dart';
import '../domain/user_interaction.dart';

typedef InteractionKey = ({String uid, String artworkId});

final interactionRepositoryProvider = Provider<InteractionRepository>(
  (ref) => FirestoreInteractionRepository(),
);

final userInteractionProvider = StreamProvider.family<
  UserInteraction?,
  InteractionKey
>((ref, key) {
  return ref
      .watch(interactionRepositoryProvider)
      .watchInteraction(key.uid, key.artworkId);
});

final savedInteractionsProvider = StreamProvider<List<UserInteraction>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    return Stream.value(const []);
  }
  return ref.watch(interactionRepositoryProvider).watchSaved(user.uid);
});

final likedInteractionsProvider = StreamProvider<List<UserInteraction>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    return Stream.value(const []);
  }
  return ref.watch(interactionRepositoryProvider).watchLiked(user.uid);
});

final savedCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return 0;
  return ref.watch(interactionRepositoryProvider).countSaved(user.uid);
});

final likedCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return 0;
  return ref.watch(interactionRepositoryProvider).countLiked(user.uid);
});

final dislikedArtworkIdsProvider = StreamProvider<Set<String>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    return Stream.value(const <String>{});
  }
  return timeoutFirstEvent(
    ref.watch(interactionRepositoryProvider).watchDislikedIds(user.uid),
    const Duration(seconds: 10),
  );
}, retry: (retryCount, error) => null);

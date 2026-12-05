import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_providers.dart';
import '../data/recommendation_repository.dart';
import '../domain/recommendation.dart';

final recommendationRepositoryProvider = Provider<RecommendationRepository>(
  (ref) => ApiRecommendationRepository(
    tokenProvider: ({bool forceRefresh = false}) async {
      final user = FirebaseAuth.instance.currentUser;
      return user == null
          ? null
          : await user.getIdToken(forceRefresh);
    },
  ),
);

final recommendationFeedProvider = FutureProvider<List<Recommendation>>((
  ref,
) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    throw const RecommendationFailure(
      'Your session is not available. Please sign in again.',
    );
  }
  return ref.watch(recommendationRepositoryProvider).fetchRecommendations();
}, retry: (retryCount, error) => null);

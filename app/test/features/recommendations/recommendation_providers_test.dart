import 'dart:async';

import 'package:arttaste/features/auth/application/auth_providers.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/recommendations/application/recommendation_providers.dart';
import 'package:arttaste/features/recommendations/domain/recommendation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_recommendation_interactions.dart';

void main() {
  test('recommendations reload for a new authenticated session', () async {
    final auth = StreamController<AppUser?>();
    final repository = FakeRecommendationRepository()
      ..items = const [
        Recommendation(
          artworkId: 'met_auth_1',
          score: 1,
          matchedCategories: ['movements'],
          explanation: 'match',
          fallback: false,
        ),
      ];
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => auth.stream),
        recommendationRepositoryProvider.overrideWithValue(repository),
      ],
    );
    final subscription = container.listen(
      recommendationFeedProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(() async {
      subscription.close();
      container.dispose();
      await auth.close();
    });

    auth.add(const AppUser(uid: 'alice', email: 'alice@example.com'));
    await pumpEventQueue();
    expect(container.read(recommendationFeedProvider).value?.single.artworkId, 'met_auth_1');
    expect(repository.calls, 1);

    auth.add(null);
    await pumpEventQueue();
    expect(container.read(recommendationFeedProvider).hasError, isTrue);

    auth.add(const AppUser(uid: 'bob', email: 'bob@example.com'));
    await pumpEventQueue();
    expect(container.read(recommendationFeedProvider).value?.single.artworkId, 'met_auth_1');
    expect(repository.calls, 2);
  });
}

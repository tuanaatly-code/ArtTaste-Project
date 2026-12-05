import 'dart:convert';

import 'package:arttaste/features/recommendations/data/recommendation_repository.dart';
import 'package:arttaste/features/recommendations/domain/recommendation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('parses recommendation response fields', () {
    final recommendation = Recommendation.fromMap({
      'artworkId': 'met_1',
      'score': 0.75,
      'matchedCategories': ['movements', 'colors'],
      'explanation': 'Matches movement: baroque; color: warm',
      'fallback': false,
    });

    expect(recommendation.artworkId, 'met_1');
    expect(recommendation.score, 0.75);
    expect(recommendation.matchedCategories, ['movements', 'colors']);
    expect(recommendation.fallback, isFalse);
  });

  test('rejects malformed recommendation fields', () {
    expect(
      () => Recommendation.fromMap({'artworkId': 'met_1'}),
      throwsA(isA<FormatException>()),
    );
  });

  test('sends the Firebase token and parses the authenticated feed', () async {
    late http.Request captured;
    final client = MockClient((request) async {
      captured = request;
      return http.Response(
        jsonEncode({
          'items': [
            {
              'artworkId': 'met_1',
              'score': 0.9,
              'matchedCategories': ['movements'],
              'explanation': 'Matches movement: baroque',
              'fallback': false,
            },
          ],
        }),
        200,
      );
    });
    final repository = ApiRecommendationRepository(
      client: client,
      baseUrl: 'http://api.example',
      tokenProvider: ({bool forceRefresh = false}) async => 'firebase-token',
    );

    final recommendations = await repository.fetchRecommendations(limit: 5);

    expect(captured.url.path, '/v1/recommendations');
    expect(captured.url.queryParameters['limit'], '5');
    expect(captured.headers['Authorization'], 'Bearer firebase-token');
    expect(recommendations.single.artworkId, 'met_1');
  });

  test('fails before HTTP when no Firebase token is available', () async {
    var called = false;
    final repository = ApiRecommendationRepository(
      client: MockClient((request) async {
        called = true;
        return http.Response('{}', 200);
      }),
      tokenProvider: ({bool forceRefresh = false}) async => null,
    );

    await expectLater(
      repository.fetchRecommendations(),
      throwsA(
        isA<RecommendationFailure>().having(
          (failure) => failure.message,
          'message',
          contains('session'),
        ),
      ),
    );
    expect(called, isFalse);
  });

  test('maps a token-provider failure to a session error', () async {
    final repository = ApiRecommendationRepository(
      client: MockClient((request) async => http.Response('{}', 200)),
      tokenProvider: ({bool forceRefresh = false}) async =>
          throw StateError('token refresh failed'),
    );

    await expectLater(
      repository.fetchRecommendations(),
      throwsA(
        isA<RecommendationFailure>().having(
          (failure) => failure.message,
          'message',
          contains('session'),
        ),
      ),
    );
  });

  test('maps a 401 to a session error', () async {
    final repository = ApiRecommendationRepository(
      client: MockClient((request) async => http.Response('{}', 401)),
      tokenProvider: ({bool forceRefresh = false}) async => 'token',
    );

    await expectLater(
      repository.fetchRecommendations(),
      throwsA(
        isA<RecommendationFailure>().having(
          (failure) => failure.message,
          'message',
          contains('expired'),
        ),
      ),
    );
  });

  test('refreshes once and retries after a 401', () async {
    var requests = 0;
    final forceRefreshes = <bool>[];
    final authorizations = <String?>[];
    final client = MockClient((request) async {
      requests++;
      authorizations.add(request.headers['Authorization']);
      if (requests == 1) {
        return http.Response('{}', 401);
      }
      return http.Response(
        jsonEncode({
          'items': [
            {
              'artworkId': 'met_1',
              'score': 0.9,
              'matchedCategories': ['movements'],
              'explanation': 'Matches movement: baroque',
              'fallback': false,
            },
          ],
        }),
        200,
      );
    });
    final repository = ApiRecommendationRepository(
      client: client,
      tokenProvider: ({bool forceRefresh = false}) async {
        forceRefreshes.add(forceRefresh);
        return forceRefresh ? 'refreshed-token' : 'stale-token';
      },
    );

    final recommendations = await repository.fetchRecommendations();

    expect(requests, 2);
    expect(forceRefreshes, [false, true]);
    expect(authorizations, [
      'Bearer stale-token',
      'Bearer refreshed-token',
    ]);
    expect(recommendations.single.artworkId, 'met_1');
  });

  test('does not retry indefinitely when both requests return 401', () async {
    var requests = 0;
    final forceRefreshes = <bool>[];
    final repository = ApiRecommendationRepository(
      client: MockClient((request) async {
        requests++;
        return http.Response('{}', 401);
      }),
      tokenProvider: ({bool forceRefresh = false}) async {
        forceRefreshes.add(forceRefresh);
        return 'token';
      },
    );

    await expectLater(
      repository.fetchRecommendations(),
      throwsA(
        isA<RecommendationFailure>().having(
          (failure) => failure.message,
          'message',
          contains('expired'),
        ),
      ),
    );
    expect(requests, 2);
    expect(forceRefreshes, [false, true]);
  });

  test('does not retry a non-401 error through token refresh', () async {
    var requests = 0;
    final forceRefreshes = <bool>[];
    final repository = ApiRecommendationRepository(
      client: MockClient((request) async {
        requests++;
        return http.Response('{}', 500);
      }),
      tokenProvider: ({bool forceRefresh = false}) async {
        forceRefreshes.add(forceRefresh);
        return 'token';
      },
    );

    await expectLater(
      repository.fetchRecommendations(),
      throwsA(
        isA<RecommendationFailure>().having(
          (failure) => failure.message,
          'message',
          contains('unavailable'),
        ),
      ),
    );
    expect(requests, 1);
    expect(forceRefreshes, [false]);
  });

  test('token refresh failure maps to a session error without retry', () async {
    var requests = 0;
    final repository = ApiRecommendationRepository(
      client: MockClient((request) async {
        requests++;
        return http.Response('{}', 401);
      }),
      tokenProvider: ({bool forceRefresh = false}) async {
        if (forceRefresh) {
          throw StateError('refresh failed');
        }
        return 'token';
      },
    );

    await expectLater(
      repository.fetchRecommendations(),
      throwsA(
        isA<RecommendationFailure>().having(
          (failure) => failure.message,
          'message',
          contains('session'),
        ),
      ),
    );
    expect(requests, 1);
  });

  test('timeouts map to a controlled failure without refresh', () async {
    final forceRefreshes = <bool>[];
    final repository = ApiRecommendationRepository(
      client: MockClient((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return http.Response('{}', 200);
      }),
      timeout: const Duration(milliseconds: 1),
      tokenProvider: ({bool forceRefresh = false}) async {
        forceRefreshes.add(forceRefresh);
        return 'token';
      },
    );

    await expectLater(
      repository.fetchRecommendations(),
      throwsA(
        isA<RecommendationFailure>().having(
          (failure) => failure.message,
          'message',
          contains('timed out'),
        ),
      ),
    );
    expect(forceRefreshes, [false]);
  });

  test('maps malformed HTTP bodies to a safe error', () async {
    final repository = ApiRecommendationRepository(
      client: MockClient((request) async => http.Response('not-json', 200)),
      tokenProvider: ({bool forceRefresh = false}) async => 'token',
    );

    await expectLater(
      repository.fetchRecommendations(),
      throwsA(isA<RecommendationFailure>()),
    );
  });
}

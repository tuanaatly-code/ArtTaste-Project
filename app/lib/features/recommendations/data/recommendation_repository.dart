import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../domain/recommendation.dart';

abstract interface class RecommendationRepository {
  Future<List<Recommendation>> fetchRecommendations({int limit = 20});
}

class RecommendationFailure implements Exception {
  const RecommendationFailure(this.message);

  final String message;
}

typedef IdTokenProvider = Future<String?> Function({bool forceRefresh});

class ApiRecommendationRepository implements RecommendationRepository {
  ApiRecommendationRepository({
    http.Client? client,
    String? baseUrl,
    this.tokenProvider,
    this.timeout = AppConfig.recommendationTimeout,
  }) : _client = client ?? http.Client(),
       _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _client;
  final String _baseUrl;
  final IdTokenProvider? tokenProvider;
  final Duration timeout;

  Future<String> _token({required bool forceRefresh}) async {
    String? token;
    try {
      token = await tokenProvider?.call(forceRefresh: forceRefresh);
    } catch (_) {
      throw const RecommendationFailure(
        'Your session is not available. Please sign in again.',
      );
    }
    if (token == null || token.isEmpty) {
      throw const RecommendationFailure(
        'Your session is not available. Please sign in again.',
      );
    }
    return token;
  }

  Future<http.Response> _request(String token, int limit) {
    final uri = Uri.parse(
      '${_baseUrl.replaceAll(RegExp(r'/$'), '')}/v1/recommendations',
    ).replace(queryParameters: {'limit': '$limit'});
    return _client
        .get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(timeout);
  }

  List<Recommendation> _parse(http.Response response) {
    if (response.statusCode == 401) {
      throw const RecommendationFailure(
        'Your session expired. Please sign in again.',
      );
    }
    if (response.statusCode != 200) {
      throw const RecommendationFailure(
        'Recommendations are temporarily unavailable.',
      );
    }
    final payload = jsonDecode(response.body);
    if (payload is! Map || payload['items'] is! List) {
      throw const RecommendationFailure(
        'The recommendation response was invalid.',
      );
    }
    return [
      for (final item in payload['items'] as List)
        if (item is Map)
          Recommendation.fromMap(Map<String, Object?>.from(item)),
    ];
  }

  @override
  Future<List<Recommendation>> fetchRecommendations({int limit = 20}) async {
    try {
      final token = await _token(forceRefresh: false);
      final response = await _request(token, limit);
      if (response.statusCode != 401) {
        return _parse(response);
      }

      final refreshedToken = await _token(forceRefresh: true);
      final retryResponse = await _request(refreshedToken, limit);
      return _parse(retryResponse);
    } on RecommendationFailure {
      rethrow;
    } on TimeoutException {
      throw const RecommendationFailure(
        'Recommendations timed out. Please try again.',
      );
    } on FormatException {
      throw const RecommendationFailure(
        'The recommendation response was invalid.',
      );
    } catch (_) {
      throw const RecommendationFailure(
        'Recommendations could not be loaded.',
      );
    }
  }
}

abstract final class AppConfig {
  /// The FastAPI base URL.
  ///
  /// Android emulator default: http://10.0.2.2:8000
  /// iOS simulator default:    http://127.0.0.1:8000
  /// Physical device:          `http://<computer-LAN-IP>:8000`
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  /// Network timeout for recommendation requests.
  ///
  /// The local default remains 20 seconds. A remote build can set a longer
  /// timeout (for example 90 seconds) to tolerate a free-host cold start.
  static const Duration recommendationTimeout = Duration(
    seconds: int.fromEnvironment(
      'RECOMMENDATION_TIMEOUT_SECONDS',
      defaultValue: 20,
    ),
  );
}

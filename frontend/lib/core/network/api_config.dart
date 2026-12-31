class ApiConfig {
  /// Para trocar: flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static const timeout = Duration(seconds: 10);
}

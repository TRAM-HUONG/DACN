class ApiConfig {
  static const String _rawBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  static String get baseUrl =>
      _rawBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  static String get apiUrl =>
      baseUrl.endsWith('/api') ? baseUrl : '$baseUrl/api';
}


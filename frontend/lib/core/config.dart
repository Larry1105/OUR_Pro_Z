/// Runtime configuration for PRO Z Flutter Web.
///
/// Pass `--dart-define=API_BASE_URL=http://127.0.0.1:8000` (or proxy origin)
/// when running against a separate origin, or omit it to use same-origin `/v1`.
class AppConfig {
  static const primaryRoles = ['개발', '프론트엔드', '백엔드', '디자인', '기획', 'AI/데이터', 'PM'];

  static const String rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String get apiBaseUrl {
    final trimmed = rawApiBaseUrl.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  /// Build a full URI for a `/v1/...` or `/health` endpoint.
  static Uri buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final base = apiBaseUrl;
    if (base.isEmpty) {
      return Uri(path: normalizedPath, queryParameters: queryParameters);
    }
    final parsed = Uri.parse('$base$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return parsed;
    }
    return parsed.replace(queryParameters: queryParameters);
  }

  /// Fictional demo schools currently registered in backend `app/policy.py`.
  static const List<String> serverSchools = ['hanbit', 'saebom', 'badagil'];

  static const Map<String, String> serverSchoolLabels = {
    'hanbit': 'hanbit (서울)',
    'saebom': 'saebom (서울)',
    'badagil': 'badagil (부산)',
  };

  static const List<String> demoKeywords = [
    'campus-map',
    'ai-assistant',
    'web-service',
    'mobile-app',
    'data-viz',
  ];
}

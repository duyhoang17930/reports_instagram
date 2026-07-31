class Redactor {
  static const String redacted = '[REDACTED]';

  static const List<String> _sensitiveKeys = <String>[
    'sessionid',
    'csrftoken',
    'cookie',
    'x-ig-www-claim',
    'x-web-session-id',
    'ds_user_id',
    'password',
  ];

  static String redact(String input) {
    var result = input;

    for (final key in _sensitiveKeys) {
      result = result.replaceAllMapped(
        RegExp('($key\\s*[=:]\\s*)([^;\\s,]+)', caseSensitive: false),
        (match) => '${match.group(1)}$redacted',
      );

      result = result.replaceAllMapped(
        RegExp('($key=)([^;\\s]+)', caseSensitive: false),
        (match) => '${match.group(1)}$redacted',
      );
    }

    return result;
  }

  static Map<String, String> redactHeaders(Map<String, String> headers) {
    return Map<String, String>.fromEntries(
      headers.entries.map(
        (entry) => MapEntry(
          entry.key,
          _isSensitive(entry.key) ? redacted : redact(entry.value),
        ),
      ),
    );
  }

  static Map<String, String> redactCookies(Map<String, String> cookies) {
    return Map<String, String>.fromEntries(
      cookies.entries.map(
        (entry) => MapEntry(
          entry.key,
          _isSensitive(entry.key) ? redacted : entry.value,
        ),
      ),
    );
  }

  static bool _isSensitive(String key) {
    final normalized = key.toLowerCase();
    return _sensitiveKeys.contains(normalized);
  }
}

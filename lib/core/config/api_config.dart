import 'package:flutter/foundation.dart';

class ApiConfig {
  ApiConfig._();

  static const String _defaultProdUrl = 'https://medguard-cqmw.onrender.com';

  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Root URL of the configured backend (trimmed, without trailing slash).
  /// On Web production (e.g. Vercel), defaults to current host origin to leverage
  /// same-origin reverse-proxying, avoiding cross-origin preflight and CORS latency.
  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) {
      final raw = _configuredBaseUrl.trim();
      return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
    }

    if (kIsWeb) {
      try {
        final origin = Uri.base.origin;
        if (origin.isNotEmpty &&
            origin.startsWith('http') &&
            !origin.contains('localhost') &&
            !origin.contains('127.0.0.1')) {
          return origin;
        }
      } catch (_) {
        // Fall back to default production backend if origin scheme is not http(s)
      }
    }

    return _defaultProdUrl;
  }

  /// Full API base URL including the `/api` route prefix
  static String get apiUrl => '$baseUrl/api';

  /// Constructs an absolute Uri for any backend path (e.g. `/uploads/file.pdf`)
  static Uri endpoint(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$baseUrl$normalizedPath');
  }

  /// Constructs an absolute Uri for an API endpoint (prefixed with `/api`)
  static Uri apiEndpoint(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$apiUrl$normalizedPath');
  }

  /// Checks if the configured backend is the production cloud environment
  static bool get isProduction =>
      baseUrl.contains('onrender.com') || baseUrl.contains('vercel.app');
}

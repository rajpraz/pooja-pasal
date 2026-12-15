import 'package:flutter/foundation.dart';

/// Where the Laravel API (../pooja_pasal_backend) lives.
///
/// Builds talk to the hosted API on Render by default. Override at build
/// time with `--dart-define=API_BASE_URL=<url>`, or pass
/// `--dart-define=API_BASE_URL=local` to use a local
/// `php artisan serve --port=8001` (the Android emulator reaches the host
/// machine via 10.0.2.2).
abstract final class ApiConfig {
  static const String hosted = 'https://pooja-pasal-api.onrender.com/api';

  static const String _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_override == 'local') {
      return !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? 'http://10.0.2.2:8001/api'
          : 'http://127.0.0.1:8001/api';
    }
    return _override.isNotEmpty ? _override : hosted;
  }

  /// The web page a shared product link opens: a preview with "Open in app".
  static Uri productShareUrl(String productId) =>
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/api/?$'), '')}/p/$productId');

  /// Where friends get the app.
  static final Uri appStoreUrl = Uri.parse(
      'https://play.google.com/store/apps/details?id=com.intopros.poojapasal');

  /// The public privacy policy page the API serves next to `/api`.
  static Uri get privacyPolicyUrl =>
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/api/?$'), '')}/privacy');
}

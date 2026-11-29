import 'package:flutter/foundation.dart' show kIsWeb;

/// Public build-time configuration only. Pass with --dart-define, e.g.
/// flutter run --dart-define=API_BASE_URL=https://api.example.in \
///   --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///   --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
/// Never put secret keys (Supabase secret, Gemini, Sarvam) here.
/// Without SUPABASE_URL + key the app runs in demo mode on sample data.
abstract final class AppConfig {
  static const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Web build is served by nginx, which proxies /api to the backend (same origin).
  /// Android emulator reaches the host machine at 10.0.2.2.
  static String get apiBaseUrl {
    if (_apiBaseUrl.isNotEmpty) return _apiBaseUrl;
    return kIsWeb ? Uri.base.origin : 'http://10.0.2.2:8000';
  }

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
}

import 'package:supabase_flutter/supabase_flutter.dart';

/// `--dart-define=SUPABASE_URL=...` / `SUPABASE_ANON_KEY=...` で有効化。
/// 未設定時はローカル専用モード（クラウド同期・ログイン不可）。
class SupabaseConfig {
  SupabaseConfig._();

  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      url.trim().isNotEmpty && anonKey.trim().isNotEmpty;

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  /// Data API の `/rest/v1` などを誤って付けた場合に取り除く。
  /// 正しい形: `https://<project-ref>.supabase.co`
  static String normalizeProjectUrl(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return value;

    // 末尾スラッシュを除去してから既知の API パスを落とす
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }

    const suffixes = <String>[
      '/rest/v1',
      '/auth/v1',
      '/storage/v1',
      '/realtime/v1',
      '/functions/v1',
    ];
    for (final suffix in suffixes) {
      if (value.toLowerCase().endsWith(suffix)) {
        value = value.substring(0, value.length - suffix.length);
        while (value.endsWith('/')) {
          value = value.substring(0, value.length - 1);
        }
        break;
      }
    }

    return value;
  }

  static Future<void> initialize() async {
    if (!isConfigured || _initialized) return;
    await Supabase.initialize(
      url: normalizeProjectUrl(url),
      publishableKey: anonKey.trim(),
    );
    _initialized = true;
  }

  static SupabaseClient? get clientOrNull =>
      _initialized ? Supabase.instance.client : null;
}

/// OAuth / メール確認 / パスワード再設定後の戻り先。
///
/// Supabase Dashboard の Authentication → URL Configuration に
/// ディープリンクと HTTPS 完了ページを Redirect URLs（と必要なら Site URL）へ追加すること。
class AuthRedirect {
  AuthRedirect._();

  static const scheme = 'com.nokorikastudio.plugmap';
  static const host = 'login-callback';

  /// 例: `com.nokorikastudio.plugmap://login-callback`
  static const uri = '$scheme://$host';

  /// メール確認完了ページ。`--dart-define=AUTH_EMAIL_REDIRECT_URL=...` で上書き可。
  static const emailConfirmRedirect = String.fromEnvironment(
    'AUTH_EMAIL_REDIRECT_URL',
    defaultValue: 'https://nokorikastudio.com/auth/confirmed/',
  );

  /// パスワード再設定の戻り先。未設定ならアプリのディープリンク。
  /// 必要なら `--dart-define=AUTH_PASSWORD_RESET_URL=...` で HTTPS に上書き可。
  static const passwordResetRedirect = String.fromEnvironment(
    'AUTH_PASSWORD_RESET_URL',
    defaultValue: '',
  );

  /// メール確認の redirect（HTTPS 完了ページ）。
  static String get emailRedirectTo {
    final web = emailConfirmRedirect.trim();
    if (web.isNotEmpty) return web;
    return uri;
  }

  /// パスワード再設定メールの redirect（既定はアプリへ戻す）。
  static String get passwordResetRedirectTo {
    final web = passwordResetRedirect.trim();
    if (web.isNotEmpty) return web;
    return uri;
  }
}

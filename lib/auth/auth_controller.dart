import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/item_photo_store.dart';
import '../data/supabase_config.dart';
import 'auth_redirect.dart';

enum AuthOutcome {
  signedIn,
  needsEmailConfirmation,

  /// すでに同じメールで登録済み（ログインへ誘導する）。
  alreadyRegistered,

  /// パスワード再設定メールを送信した。
  passwordResetEmailSent,

  /// ブラウザ／外部画面で OAuth を開始した。完了は [onAuthStateChange] で受け取る。
  oauthRedirected,
}

/// Supabase Auth の薄いラッパ。未設定時は常に未ログイン。
class AuthController extends ChangeNotifier {
  AuthController() {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return;
    _user = client.auth.currentUser;
    _subscription = client.auth.onAuthStateChange.listen((data) {
      _user = data.session?.user;
      if (data.event == AuthChangeEvent.passwordRecovery) {
        _passwordRecoveryPending = true;
      }
      notifyListeners();
    });
  }

  StreamSubscription<AuthState>? _subscription;
  User? _user;
  var _passwordRecoveryPending = false;

  User? get user => _user;

  bool get isSignedIn => _user != null;

  bool get isCloudAvailable => SupabaseConfig.isInitialized;

  /// リカバリーリンク経由でセッションが付いたとき true。新パスワード設定後にクリア。
  bool get passwordRecoveryPending => _passwordRecoveryPending;

  String? get email => _user?.email;

  /// Google などのプロバイダが返すアバター URL。なければ null。
  String? get avatarUrl {
    final meta = _user?.userMetadata;
    if (meta == null) return null;
    for (final key in const ['avatar_url', 'picture']) {
      final value = meta[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  Future<AuthOutcome> signIn({
    required String email,
    required String password,
  }) async {
    final client = _requireClient();
    final response = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final session = response.session;
    if (session == null) {
      throw const AuthException(
        'セッションを取得できませんでした。メール確認設定を確認してください。',
      );
    }
    _user = session.user;
    _passwordRecoveryPending = false;
    notifyListeners();
    return AuthOutcome.signedIn;
  }

  Future<AuthOutcome> signUp({
    required String email,
    required String password,
  }) async {
    final client = _requireClient();
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: kIsWeb ? null : AuthRedirect.emailRedirectTo,
    );

    final session = response.session;
    if (session != null) {
      _user = session.user;
      _passwordRecoveryPending = false;
      notifyListeners();
      return AuthOutcome.signedIn;
    }

    final user = response.user;
    if (user != null) {
      // Confirm email オン時、既存メールはエラーにせず user を返すことがある。
      // identities が空なら「すでに登録済み」とみなす。
      final identities = user.identities;
      if (identities == null || identities.isEmpty) {
        return AuthOutcome.alreadyRegistered;
      }
      return AuthOutcome.needsEmailConfirmation;
    }

    throw const AuthException(
      '登録に失敗しました。別のメールで試すか、設定を確認してください。',
    );
  }

  Future<AuthOutcome> requestPasswordReset({required String email}) async {
    final client = _requireClient();
    await client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: kIsWeb ? null : AuthRedirect.passwordResetRedirectTo,
    );
    return AuthOutcome.passwordResetEmailSent;
  }

  Future<void> updatePassword(String newPassword) async {
    final client = _requireClient();
    final response = await client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
    _user = response.user;
    _passwordRecoveryPending = false;
    notifyListeners();
  }

  void clearPasswordRecoveryPending() {
    if (!_passwordRecoveryPending) return;
    _passwordRecoveryPending = false;
    notifyListeners();
  }

  Future<AuthOutcome> signInWithGoogle() =>
      _signInWithOAuth(OAuthProvider.google);

  Future<AuthOutcome> signInWithApple() =>
      _signInWithOAuth(OAuthProvider.apple);

  Future<AuthOutcome> _signInWithOAuth(OAuthProvider provider) async {
    final client = _requireClient();
    final launched = await client.auth.signInWithOAuth(
      provider,
      redirectTo: kIsWeb ? null : AuthRedirect.uri,
      authScreenLaunchMode:
          kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
    );
    if (!launched) {
      throw const AuthException('ログイン画面を開けませんでした');
    }
    return AuthOutcome.oauthRedirected;
  }

  Future<void> signOut() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return;
    await client.auth.signOut();
    _user = null;
    _passwordRecoveryPending = false;
    notifyListeners();
  }

  /// クラウド上のアカウント・同期データ・写真を削除し、端末のセッションを切る。
  /// 端末内のインベントリ JSON / 写真は残る。
  Future<void> deleteAccount({ItemPhotoStore? photos}) async {
    final client = _requireClient();
    final user = client.auth.currentUser;
    if (user == null) {
      throw const AuthException('ログインしていません');
    }

    // Storage オブジェクトが残っていると auth.users 削除が失敗するため先に消す
    await (photos ?? ItemPhotoStore()).deleteAllRemoteForUser(user.id);

    await client.rpc('delete_own_account');
    // auth.users 削除後もローカルに JWT が残るため明示的にクリアする
    try {
      await client.auth.signOut();
    } catch (_) {
      // ユーザーが既に無い場合の signOut 失敗は無視
    }
    _user = null;
    _passwordRecoveryPending = false;
    notifyListeners();
  }

  SupabaseClient _requireClient() {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      throw StateError('Supabase が設定されていません');
    }
    return client;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

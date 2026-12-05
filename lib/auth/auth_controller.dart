import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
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
      if (data.session == null) {
        _localAppleDisplayName = null;
      }
      if (data.event == AuthChangeEvent.passwordRecovery) {
        _passwordRecoveryPending = true;
      }
      notifyListeners();
    });
  }

  StreamSubscription<AuthState>? _subscription;
  User? _user;
  var _passwordRecoveryPending = false;

  /// Apple が初回だけ返す氏名。端末メモリのみ（Supabase には送らない）。
  String? _localAppleDisplayName;

  User? get user => _user;

  bool get isSignedIn => _user != null;

  bool get isCloudAvailable => SupabaseConfig.isInitialized;

  /// リカバリーリンク経由でセッションが付いたとき true。新パスワード設定後にクリア。
  bool get passwordRecoveryPending => _passwordRecoveryPending;

  String? get email => _user?.email;

  /// プロバイダ／ローカルから取れた氏名。無ければ null（メールは含めない）。
  String? get personName {
    final local = _localAppleDisplayName?.trim();
    if (local != null && local.isNotEmpty) return local;

    final meta = _user?.userMetadata;
    if (meta == null) return null;
    for (final key in const ['full_name', 'name']) {
      final value = meta[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    final given = meta['given_name'];
    final family = meta['family_name'];
    final parts = <String>[
      if (given is String && given.trim().isNotEmpty) given.trim(),
      if (family is String && family.trim().isNotEmpty) family.trim(),
    ];
    if (parts.isNotEmpty) return parts.join(' ');
    return null;
  }

  /// 画面表示用。氏名があれば氏名、なければメール。
  String? get displayName => personName ?? email;

  /// Google などのプロバイダが返すアバター URL。Apple は提供しない。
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

  /// アバターが無いときの頭文字。
  String get avatarInitials {
    final name = displayName?.trim();
    if (name == null || name.isEmpty) return '?';
    final cleaned = name.replaceAll(RegExp(r'@.*'), '').trim();
    if (cleaned.isEmpty) return '?';
    final runes = cleaned.runes.toList();
    return String.fromCharCode(runes.first).toUpperCase();
  }

  bool get isAppleUser {
    final identities = _user?.identities;
    if (identities != null &&
        identities.any((i) => i.provider.toLowerCase() == 'apple')) {
      return true;
    }
    final email = _user?.email ?? '';
    return email.endsWith('@privaterelay.appleid.com');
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

  Future<AuthOutcome> signInWithApple() async {
    // iOS / macOS はネイティブ Sign in with Apple（ディープリンク不要で確実）。
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      return _signInWithAppleNative();
    }
    return _signInWithOAuth(OAuthProvider.apple);
  }

  Future<AuthOutcome> _signInWithAppleNative() async {
    final client = _requireClient();
    final rawNonce = client.auth.generateRawNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

    final AuthorizationCredentialAppleID credential;
    try {
      credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        throw const AuthException('ログインをキャンセルしました');
      }
      throw AuthException('Apple ログインに失敗しました: ${e.message}');
    }

    final idToken = credential.identityToken;
    if (idToken == null || idToken.isEmpty) {
      throw const AuthException('Apple から ID トークンを取得できませんでした');
    }

    final response = await client.auth.signInWithIdToken(
      provider: OAuthProvider.apple,
      idToken: idToken,
      nonce: rawNonce,
    );
    final session = response.session;
    if (session == null) {
      throw const AuthException('セッションを取得できませんでした');
    }

    // 氏名は初回のみ Apple が返すことがある。表示専用（Supabase には保存しない）。
    final given = credential.givenName?.trim();
    final family = credential.familyName?.trim();
    final parts = <String>[
      if (given != null && given.isNotEmpty) given,
      if (family != null && family.isNotEmpty) family,
    ];
    _localAppleDisplayName = parts.isEmpty ? null : parts.join(' ');

    _user = client.auth.currentUser ?? session.user;
    _passwordRecoveryPending = false;
    notifyListeners();
    return AuthOutcome.signedIn;
  }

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
    _localAppleDisplayName = null;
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
    _localAppleDisplayName = null;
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

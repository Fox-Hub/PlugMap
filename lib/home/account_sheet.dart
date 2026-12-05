import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_controller.dart';
import '../layout/adaptive_panel.dart';
import '../layout/breakpoints.dart';
import '../theme/app_theme.dart';

Future<void> showAccountSheet({
  required BuildContext context,
  required AuthController auth,
  required DateTime? lastSyncedAt,
  required String? lastSyncError,
  required Future<void> Function() onSyncNow,
  required Future<void> Function() onSignedIn,
  Future<void> Function()? onAccountDeleted,
  Future<void> Function()? onShowTutorial,
}) {
  return showPlugMapPanel<void>(
    context: context,
    builder: (context) {
      final body = _AccountSheetBody(
        auth: auth,
        lastSyncedAt: lastSyncedAt,
        lastSyncError: lastSyncError,
        onSyncNow: onSyncNow,
        onSignedIn: onSignedIn,
        onAccountDeleted: onAccountDeleted,
        onShowTutorial: onShowTutorial,
      );
      if (isPlugMapWide(context)) {
        return SingleChildScrollView(child: body);
      }
      final size = MediaQuery.sizeOf(context);
      final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
      // キーボード分を引かないと横画面でシートが画面外に押し出され、
      // 暗いバリアだけが残って真っ暗に見える。
      final maxHeight =
          ((size.height - bottomInset) * 0.88).clamp(160.0, size.height);
      return AnimatedPadding(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(child: body),
        ),
      );
    },
  );
}

class _AccountSheetBody extends StatefulWidget {
  const _AccountSheetBody({
    required this.auth,
    required this.lastSyncedAt,
    required this.lastSyncError,
    required this.onSyncNow,
    required this.onSignedIn,
    this.onAccountDeleted,
    this.onShowTutorial,
  });

  final AuthController auth;
  final DateTime? lastSyncedAt;
  final String? lastSyncError;
  final Future<void> Function() onSyncNow;
  final Future<void> Function() onSignedIn;
  final Future<void> Function()? onAccountDeleted;
  final Future<void> Function()? onShowTutorial;

  @override
  State<_AccountSheetBody> createState() => _AccountSheetBodyState();
}

enum _AuthPane {
  login,
  signUp,
  checkEmail,
  forgotPassword,
  resetEmailSent,
  setNewPassword,
}

class _AccountSheetBodyState extends State<_AccountSheetBody> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordConfirmController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  var _busy = false;
  String? _error;
  var _pane = _AuthPane.login;
  var _awaitingOAuth = false;
  var _finishingOAuth = false;
  String? _pendingConfirmEmail;
  String? _pendingResetEmail;

  @override
  void initState() {
    super.initState();
    if (widget.auth.passwordRecoveryPending) {
      _pane = _AuthPane.setNewPassword;
    }
    widget.auth.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    widget.auth.removeListener(_onAuthChanged);
    _emailController.dispose();
    _passwordController.dispose();
    _passwordConfirmController.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (widget.auth.passwordRecoveryPending &&
        _pane != _AuthPane.setNewPassword &&
        !_finishingOAuth) {
      setState(() {
        _pane = _AuthPane.setNewPassword;
        _error = null;
        _passwordController.clear();
        _passwordConfirmController.clear();
      });
      return;
    }
    if (!_awaitingOAuth || !widget.auth.isSignedIn || _finishingOAuth) return;
    _finishingOAuth = true;
    _awaitingOAuth = false;
    unawaited(_finishAfterSignIn(successMessage: 'ログインしました'));
  }

  String _formatSyncedAt(DateTime? value) {
    if (value == null) return 'まだ同期していません';
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}/${two(local.month)}/${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  void _switchPane(_AuthPane pane) {
    setState(() {
      _pane = pane;
      _error = null;
      _awaitingOAuth = false;
      if (pane != _AuthPane.checkEmail) {
        _pendingConfirmEmail = null;
      }
      if (pane != _AuthPane.resetEmailSent &&
          pane != _AuthPane.forgotPassword) {
        _pendingResetEmail = null;
      }
      if (pane != _AuthPane.setNewPassword) {
        _passwordController.clear();
        _passwordConfirmController.clear();
      }
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    final isSignUp = _pane == _AuthPane.signUp;
    AuthOutcome outcome;
    try {
      if (isSignUp) {
        outcome = await widget.auth.signUp(
          email: _emailController.text,
          password: _passwordController.text,
        );
      } else {
        outcome = await widget.auth.signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _friendlyAuthError(e);
      });
      return;
    }

    if (!mounted) return;

    if (outcome == AuthOutcome.alreadyRegistered) {
      setState(() {
        _busy = false;
        _pane = _AuthPane.login;
        _error = 'このメールはすでに登録されています。'
            'ログインするか、パスワードを忘れた場合は再設定してください。';
        _passwordController.clear();
        _passwordConfirmController.clear();
      });
      return;
    }

    if (outcome == AuthOutcome.needsEmailConfirmation) {
      setState(() {
        _busy = false;
        _error = null;
        _pendingConfirmEmail = _emailController.text.trim();
        _pane = _AuthPane.checkEmail;
        _passwordController.clear();
        _passwordConfirmController.clear();
      });
      return;
    }

    await _finishAfterSignIn(
      successMessage: isSignUp ? 'アカウントを作成して同期を開始しました' : 'ログインしました',
    );
  }

  Future<void> _submitPasswordResetRequest() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'メールを入力してください');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.requestPasswordReset(email: email);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _pendingResetEmail = email;
        _pane = _AuthPane.resetEmailSent;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _friendlyAuthError(e);
      });
    }
  }

  Future<void> _submitNewPassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.updatePassword(_passwordController.text);
      if (!mounted) return;
      await _finishAfterSignIn(successMessage: 'パスワードを更新しました');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _friendlyAuthError(e);
      });
    }
  }

  Future<void> _signInWithOAuth(
    Future<AuthOutcome> Function() signIn,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
      _awaitingOAuth = false;
    });

    try {
      final outcome = await signIn();
      if (!mounted) return;
      if (outcome == AuthOutcome.oauthRedirected) {
        setState(() {
          _busy = false;
          _awaitingOAuth = true;
        });
        return;
      }
      await _finishAfterSignIn(successMessage: 'ログインしました');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _awaitingOAuth = false;
        _error = _friendlyAuthError(e);
      });
    }
  }

  Future<void> _finishAfterSignIn({required String successMessage}) async {
    if (!mounted) return;
    // 横画面ではキーボード付きのまま同期を待つとシートが画面外になり真っ暗に見える。
    FocusScope.of(context).unfocus();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final onSignedIn = widget.onSignedIn;

    // 先に閉じてホームへ戻す（同期は閉じたあとに続ける）
    navigator.pop();

    String? syncWarning;
    try {
      await onSignedIn();
    } catch (e) {
      syncWarning = 'ログインは成功しましたが、同期に失敗しました: ${_shortError(e)}';
    }

    messenger.showSnackBar(
      SnackBar(content: Text(syncWarning ?? successMessage)),
    );
  }

  Future<void> _signOut() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signOut();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(content: Text('ログアウトしました。データは端末内に残っています。')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _shortError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('アカウントを削除しますか？'),
          content: const Text(
            'クラウド上のアカウント、同期データ、写真を削除します。'
            'この操作は取り消せません。\n\n'
            '端末内のデータはそのまま残ります。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: const Text('削除する'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await _deleteAccount();
  }

  Future<void> _deleteAccount() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.deleteAccount();
      try {
        await widget.onAccountDeleted?.call();
      } catch (_) {
        // ローカル同期状態のクリア失敗は削除成功を妨げない
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('アカウントを削除しました。端末内のデータは残っています。'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _friendlyAuthError(e);
      });
    }
  }

  Future<void> _syncNow() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSyncNow();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('同期しました')),
      );
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _shortError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _shortError(Object error) {
    if (error is AuthException) return error.message;
    final text = error.toString();
    return text.replaceFirst(RegExp(r'^Exception:\s*'), '');
  }

  String _friendlyAuthError(Object error) {
    final text = _shortError(error);
    final lower = text.toLowerCase();
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid_credentials')) {
      return 'メールまたはパスワードが違います';
    }
    if (lower.contains('rate limit') ||
        lower.contains('over_email_send_rate_limit') ||
        lower.contains('429')) {
      return 'メール送信の上限に達しました。'
          'しばらく待ってから再試行してください（組み込みメールはだいたい1時間あたり数通です）。';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already been registered') ||
        lower.contains('already registered')) {
      return 'このメールはすでに登録されています。'
          'ログインするか、パスワードを忘れた場合は再設定してください。';
    }
    if (lower.contains('password should be at least') ||
        lower.contains('weak_password')) {
      return 'パスワードは6文字以上にしてください';
    }
    if (lower.contains('email not confirmed') ||
        lower.contains('email_not_confirmed')) {
      return 'メール確認が必要です。確認リンクを開くか、Supabase で Confirm email をオフにしてください';
    }
    if (lower.contains('could not find the function') ||
        lower.contains('pgrst202')) {
      return 'アカウント削除用の関数がありません。'
          'Supabase SQL Editor で migrations/007_fix_delete_own_account_owner.sql を実行してください';
    }
    if (lower.contains('permission denied') ||
        lower.contains('42501')) {
      return 'クラウドへの権限がありません。'
          'Supabase SQL Editor で migrations/001〜007 を実行してください';
    }
    if (lower.contains('invalid path specified') ||
        lower.contains('pgrst125')) {
      return 'SUPABASE_URL が正しくありません。'
          'https://xxxx.supabase.co だけを指定し、/rest/v1 は付けないでください';
    }
    if (lower.contains('failed host lookup') ||
        lower.contains('socketexception') ||
        lower.contains('network')) {
      return 'ネットワークに接続できません。URL と通信環境を確認してください';
    }
    if (lower.contains('invalid api key') ||
        lower.contains('jwt') ||
        lower.contains('unauthorized')) {
      return 'APIキーまたはURLが正しくない可能性があります。'
          'Project URL と anon/publishable キーを確認してください';
    }
    if (lower.contains('キャンセル')) {
      return 'ログインをキャンセルしました';
    }
    if (lower.contains('provider is not enabled') ||
        lower.contains('unsupported provider') ||
        lower.contains('validation_failed') ||
        lower.contains('unacceptable audience') ||
        lower.contains('audience')) {
      return 'このログイン方法の設定を確認してください。'
          'Supabase の Authentication → Providers → Apple に '
          'Bundle ID（com.nokorikastudio.plugmap）を Client IDs へ追加し、'
          'Google / Apple を有効にしてください';
    }
    if (lower.contains('redirect') && lower.contains('not allowed')) {
      return 'リダイレクト URL が許可されていません。'
          'Supabase の URL Configuration に '
          'com.nokorikastudio.plugmap://login-callback と '
          'https://nokorikastudio.com/auth/confirmed/ を追加してください';
    }
    // 原因が分かるよう、原文も残す
    return '認証に失敗しました: $text';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: widget.auth,
        builder: (context, _) {
          if (!widget.auth.isCloudAvailable) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'アカウント',
                    style: PlugMapTextStyles.sheetTitle,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'クラウド同期は未設定です。SUPABASE_URL と SUPABASE_ANON_KEY を '
                    'dart-define で渡すとログインできます。今は端末内のみ保存されます。',
                    style: TextStyle(color: PlugMapColors.slate, height: 1.4),
                  ),
                  if (widget.onShowTutorial != null) ...[
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.pop(context);
                        await widget.onShowTutorial!();
                      },
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('使い方をもう一度'),
                    ),
                  ],
                ],
              ),
            );
          }

          // リカバリーリンク直後はセッション付きでも「ログイン済み」ではなく再設定を優先する
          final recovery =
              widget.auth.passwordRecoveryPending ||
              _pane == _AuthPane.setNewPassword;
          if (recovery) {
            return _buildSetNewPasswordPane();
          }

          if (widget.auth.isSignedIn) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'アカウント',
                    style: PlugMapTextStyles.sheetTitle,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: PlugMapColors.tealSoft,
                        backgroundImage: widget.auth.avatarUrl != null
                            ? NetworkImage(widget.auth.avatarUrl!)
                            : null,
                        child: widget.auth.avatarUrl == null
                            ? Text(
                                widget.auth.avatarInitials,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: PlugMapColors.teal,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.auth.personName ??
                                  widget.auth.email ??
                                  'ログイン中',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            if (widget.auth.personName != null &&
                                widget.auth.email != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                widget.auth.email!,
                                style: const TextStyle(
                                  color: PlugMapColors.slate,
                                  fontSize: 12,
                                ),
                              ),
                            ] else if (widget.auth.isAppleUser) ...[
                              const SizedBox(height: 2),
                              const Text(
                                'Appleでログイン中',
                                style: TextStyle(
                                  color: PlugMapColors.slate,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '最終同期: ${_formatSyncedAt(widget.lastSyncedAt)}',
                    style: const TextStyle(color: PlugMapColors.slate),
                  ),
                  if (widget.lastSyncError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      widget.lastSyncError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _busy ? null : _syncNow,
                    icon: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded),
                    label: const Text('今すぐ同期'),
                  ),
                  if (widget.onShowTutorial != null) ...[
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              Navigator.pop(context);
                              await widget.onShowTutorial!();
                            },
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('使い方をもう一度'),
                    ),
                  ],
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: _busy ? null : _signOut,
                    child: const Text('ログアウト'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _confirmDeleteAccount,
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    child: const Text('アカウントを削除'),
                  ),
                ],
              ),
            );
          }

          if (_pane == _AuthPane.checkEmail) {
            return _buildCheckEmailPane();
          }
          if (_pane == _AuthPane.forgotPassword) {
            return _buildForgotPasswordPane();
          }
          if (_pane == _AuthPane.resetEmailSent) {
            return _buildResetEmailSentPane();
          }

          final isSignUp = _pane == _AuthPane.signUp;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isSignUp ? '新規登録' : 'ログイン',
                    style: PlugMapTextStyles.sheetTitle,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isSignUp
                        ? 'メール登録後、確認リンクを開いてからログインできます。'
                            'Google / Apple なら確認メールは不要です。'
                        : 'ログインすると編集内容がクラウドへ自動同期されます。'
                            '未ログイン時は端末内のみです。',
                    style: const TextStyle(color: PlugMapColors.slate),
                  ),
                  const SizedBox(height: 16),
                  if (widget.onShowTutorial != null) ...[
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              Navigator.pop(context);
                              await widget.onShowTutorial!();
                            },
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('使い方をもう一度'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _signInWithOAuth(widget.auth.signInWithGoogle),
                    icon: const Icon(Icons.g_mobiledata_rounded, size: 22),
                    label: Text(isSignUp ? 'Google で登録' : 'Google でログイン'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _signInWithOAuth(widget.auth.signInWithApple),
                    icon: const Icon(Icons.apple, size: 20),
                    label: Text(isSignUp ? 'Apple で登録' : 'Apple でログイン'),
                  ),
                  if (_awaitingOAuth) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'ブラウザで認証を完了すると、自動でここに戻ります。',
                      style: TextStyle(
                        color: PlugMapColors.slate,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          isSignUp ? 'またはメールで登録' : 'またはメールでログイン',
                          style: TextStyle(
                            color: PlugMapColors.slate.withValues(alpha: 0.9),
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'メール',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'メールを入力してください';
                      }
                      if (!value.contains('@')) {
                        return 'メールの形式を確認してください';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    autofillHints: [
                      if (isSignUp) AutofillHints.newPassword else AutofillHints.password,
                    ],
                    decoration: const InputDecoration(
                      labelText: 'パスワード',
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'パスワードを入力してください';
                      }
                      if (value.length < 6) {
                        return '6文字以上にしてください';
                      }
                      return null;
                    },
                  ),
                  if (isSignUp) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordConfirmController,
                      obscureText: true,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: const InputDecoration(
                        labelText: 'パスワード（確認）',
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return '確認用パスワードを入力してください';
                        }
                        if (value != _passwordController.text) {
                          return 'パスワードが一致しません';
                        }
                        return null;
                      },
                    ),
                  ],
                  if (!isSignUp)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () => _switchPane(_AuthPane.forgotPassword),
                        child: const Text('パスワードを忘れた'),
                      ),
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(isSignUp ? '登録する' : 'ログイン'),
                  ),
                  if (!isSignUp &&
                      _error != null &&
                      _error!.contains('すでに登録されています'))
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _switchPane(_AuthPane.forgotPassword),
                      child: const Text('パスワードを再設定する'),
                    ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _switchPane(
                              isSignUp ? _AuthPane.login : _AuthPane.signUp,
                            ),
                    child: Text(
                      isSignUp ? 'すでにアカウントがある方はログイン' : 'アカウントを作成',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCheckEmailPane() {
    final email = _pendingConfirmEmail ?? _emailController.text.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '確認メールを送信しました',
            style: PlugMapTextStyles.sheetTitle,
          ),
          const SizedBox(height: 8),
          Text(
            email.isEmpty
                ? 'メール内のリンクを開いて認証を完了してから、アプリでログインしてください。'
                : '$email 宛てに確認メールを送りました。'
                    'PC のメールでも開けます。完了ページが出たらタブを閉じ、'
                    'アプリでログインしてください。',
            style: const TextStyle(color: PlugMapColors.slate, height: 1.4),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => _switchPane(_AuthPane.login),
            child: const Text('ログイン画面へ'),
          ),
        ],
      ),
    );
  }

  Widget _buildForgotPasswordPane() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'パスワード再設定',
            style: PlugMapTextStyles.sheetTitle,
          ),
          const SizedBox(height: 4),
          const Text(
            '登録メール宛に再設定リンクを送ります。'
            'リンクはこのアプリが入りの端末で開いてください。',
            style: TextStyle(color: PlugMapColors.slate),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'メール',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submitPasswordResetRequest,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('再設定メールを送る'),
          ),
          TextButton(
            onPressed: _busy ? null : () => _switchPane(_AuthPane.login),
            child: const Text('ログインに戻る'),
          ),
        ],
      ),
    );
  }

  Widget _buildResetEmailSentPane() {
    final email = _pendingResetEmail ?? _emailController.text.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '再設定メールを送信しました',
            style: PlugMapTextStyles.sheetTitle,
          ),
          const SizedBox(height: 8),
          Text(
            email.isEmpty
                ? 'メール内のリンクをこの端末で開くと、アプリで新しいパスワードを設定できます。'
                : '$email 宛てに再設定メールを送りました。'
                    'リンクをこの端末（スマホ）で開くとアプリに戻り、'
                    '新しいパスワードを設定できます。',
            style: const TextStyle(color: PlugMapColors.slate, height: 1.4),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => _switchPane(_AuthPane.login),
            child: const Text('ログイン画面へ'),
          ),
        ],
      ),
    );
  }

  Widget _buildSetNewPasswordPane() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '新しいパスワード',
              style: PlugMapTextStyles.sheetTitle,
            ),
            const SizedBox(height: 4),
            const Text(
              '再設定リンクから戻ってきたので、新しいパスワードを設定してください。',
              style: TextStyle(color: PlugMapColors.slate),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(
                labelText: '新しいパスワード',
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'パスワードを入力してください';
                }
                if (value.length < 6) {
                  return '6文字以上にしてください';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordConfirmController,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(
                labelText: '新しいパスワード（確認）',
              ),
              validator: (value) {
                if (value != _passwordController.text) {
                  return 'パスワードが一致しません';
                }
                return null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _submitNewPassword,
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('パスワードを更新'),
            ),
          ],
        ),
      ),
    );
  }
}

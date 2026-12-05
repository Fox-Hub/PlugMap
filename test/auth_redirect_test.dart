import 'package:flutter_test/flutter_test.dart';
import 'package:plug_map/auth/auth_redirect.dart';

void main() {
  test('OAuth redirect URI matches Android/iOS deep link scheme', () {
    expect(AuthRedirect.scheme, 'com.nokorikastudio.plugmap');
    expect(AuthRedirect.host, 'login-callback');
    expect(AuthRedirect.uri, 'com.nokorikastudio.plugmap://login-callback');
  });

  test('emailRedirectTo defaults to the hosted confirmation page', () {
    expect(
      AuthRedirect.emailRedirectTo,
      'https://nokorikastudio.com/auth/confirmed/',
    );
  });

  test('passwordResetRedirectTo defaults to the app deep link', () {
    expect(AuthRedirect.passwordResetRedirectTo, AuthRedirect.uri);
  });
}

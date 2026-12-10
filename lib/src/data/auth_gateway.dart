import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;

import 'rewards_repository.dart';

/// Sign-in methods. Demo mode has no login.
abstract class AuthGateway {
  bool get signedIn;
  Stream<bool> get changes;
  Future<void> sendEmailCode(String email);
  Future<void> verifyEmailCode(String email, String code);
  Future<void> signInWithGoogle();
  Future<void> signInWithApple();
  Future<void> signOut();

  /// Ends the session on every device signed in to this account.
  Future<void> signOutEverywhere();

  /// Email of the signed-in account, if any.
  String? get email;
}

class AuthException extends RewardsException {
  AuthException(super.code);
}

/// Supabase Auth. Google and Apple use the OAuth redirect flow and come back
/// through the `app.vello://login-callback` deep link (configured in
/// AndroidManifest.xml and Info.plist). Each provider must also be enabled
/// in the Supabase dashboard (Authentication > Providers).
class SupabaseAuthGateway implements AuthGateway {
  SupabaseAuthGateway(this._db);
  final SupabaseClient _db;

  static const redirect = 'app.vello://login-callback';

  @override
  bool get signedIn => _db.auth.currentSession != null;

  @override
  Stream<bool> get changes =>
      _db.auth.onAuthStateChange.map((s) => s.session != null);

  Future<void> _guard(Future<void> Function() f) async {
    try {
      await f();
    } on AuthApiException catch (e) {
      throw AuthException(e.code == 'otp_expired' ? 'bad_code' : 'auth_failed');
    } on AuthRetryableFetchException {
      throw AuthException('network');
    }
  }

  @override
  Future<void> sendEmailCode(String email) => _guard(
    () => _db.auth.signInWithOtp(email: email.trim(), shouldCreateUser: true),
  );

  @override
  Future<void> verifyEmailCode(String email, String code) => _guard(() async {
    await _db.auth.verifyOTP(
      email: email.trim(),
      token: code.trim(),
      type: OtpType.email,
    );
  });

  @override
  Future<void> signInWithGoogle() => _guard(
    () async =>
        _db.auth.signInWithOAuth(OAuthProvider.google, redirectTo: redirect),
  );

  @override
  Future<void> signInWithApple() => _guard(
    () async =>
        _db.auth.signInWithOAuth(OAuthProvider.apple, redirectTo: redirect),
  );

  @override
  Future<void> signOut() => _db.auth.signOut();

  @override
  Future<void> signOutEverywhere() =>
      _db.auth.signOut(scope: SignOutScope.global);

  @override
  String? get email => _db.auth.currentUser?.email;
}

/// Used by tests to exercise the login screen without a server.
class FakeAuthGateway implements AuthGateway {
  final _ctrl = StreamController<bool>.broadcast();
  bool _signedIn = false;
  String? sentTo;

  @override
  bool get signedIn => _signedIn;

  @override
  Stream<bool> get changes => _ctrl.stream;

  @override
  Future<void> sendEmailCode(String email) async => sentTo = email;

  @override
  Future<void> verifyEmailCode(String email, String code) async {
    if (code != '123456') throw AuthException('bad_code');
    _signedIn = true;
    _ctrl.add(true);
  }

  @override
  Future<void> signInWithGoogle() async {
    _signedIn = true;
    _ctrl.add(true);
  }

  @override
  Future<void> signInWithApple() => signInWithGoogle();

  @override
  Future<void> signOut() async {
    _signedIn = false;
    _ctrl.add(false);
  }

  @override
  Future<void> signOutEverywhere() => signOut();

  @override
  String? get email => _signedIn ? sentTo : null;
}

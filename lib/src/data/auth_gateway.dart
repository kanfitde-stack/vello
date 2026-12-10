import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;

import 'rewards_repository.dart';

/// Sign-in methods. Demo mode has no login.
abstract class AuthGateway {
  bool get signedIn;
  Stream<bool> get changes;
  /// Emails a sign-in link. Opening it on the phone signs the user in
  /// through the `app.vello://login-callback` deep link.
  Future<void> sendEmailLink(String email);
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

/// Supabase Auth. The email link, Google and Apple use the OAuth redirect flow and come back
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

  /// Uses Supabase's default email templates, which only carry a link
  /// (editing them to show a code needs custom SMTP). supabase_flutter
  /// picks up the deep link and finishes the sign-in by itself.
  @override
  Future<void> sendEmailLink(String email) => _guard(
    () => _db.auth.signInWithOtp(
      email: email.trim(),
      shouldCreateUser: true,
      emailRedirectTo: redirect,
    ),
  );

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
  Future<void> sendEmailLink(String email) async => sentTo = email;

  /// Simulates the user tapping the link in the email.
  void openEmailLink() {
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

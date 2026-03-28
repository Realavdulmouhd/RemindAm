import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud_config.dart';

/// Who is signed in, as far as the app knows.
sealed class AccountState {
  const AccountState();
}

/// This build has no cloud settings. The app is a local book only.
class AccountUnavailable extends AccountState {
  const AccountUnavailable();
}

class SignedOut extends AccountState {
  const SignedOut();
}

class SignedIn extends AccountState {
  const SignedIn({required this.userId, required this.email});
  final String userId;
  final String? email;
}

/// Owner sign-in. Google handles passwords and account recovery; RemindAm
/// never sees or stores a password.
abstract interface class AccountService {
  AccountState get current;
  Stream<AccountState> get changes;
  Future<void> signInWithGoogle();

  /// Ends the cloud session. The book and any changes waiting to sync stay
  /// on the phone.
  Future<void> signOut();
}

class SupabaseAccountService implements AccountService {
  SupabaseAccountService(this._client, this._config);

  final SupabaseClient _client;
  final CloudConfig _config;
  bool _googleReady = false;

  @override
  AccountState get current => _from(_client.auth.currentUser);

  @override
  Stream<AccountState> get changes =>
      _client.auth.onAuthStateChange.map((e) => _from(e.session?.user));

  static AccountState _from(User? u) =>
      u == null ? const SignedOut() : SignedIn(userId: u.id, email: u.email);

  @override
  Future<void> signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(
        serverClientId: _config.googleWebClientId,
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? _config.googleIosClientId
            : null,
      );
      _googleReady = true;
    }
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthException('Google did not return an ID token');
    }
    await _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
    if (_googleReady) await GoogleSignIn.instance.signOut();
  }
}

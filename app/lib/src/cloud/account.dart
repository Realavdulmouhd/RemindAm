import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud_config.dart';
import 'nonce.dart';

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

/// The Google side of sign-in, so tests can stand in for the plugin.
abstract interface class GoogleIdTokenSource {
  /// Called once per app run, before [idToken]. [nonce] is the hashed nonce
  /// Google puts into the ID token.
  Future<void> initialize({
    required String serverClientId,
    String? clientId,
    required String nonce,
  });

  /// Shows Google's account picker and returns the ID token, or null if
  /// Google returned none. Throws if the owner cancels.
  Future<String?> idToken();
  Future<void> signOut();
}

class PluginGoogleIdTokenSource implements GoogleIdTokenSource {
  @override
  Future<void> initialize({
    required String serverClientId,
    String? clientId,
    required String nonce,
  }) => GoogleSignIn.instance.initialize(
    serverClientId: serverClientId,
    clientId: clientId,
    nonce: nonce,
  );

  @override
  Future<String?> idToken() async =>
      (await GoogleSignIn.instance.authenticate()).authentication.idToken;

  @override
  Future<void> signOut() => GoogleSignIn.instance.signOut();
}

/// Exchanges a Google ID token and the raw nonce for a Supabase session.
typedef IdTokenExchange = Future<void> Function({
  required String idToken,
  required String nonce,
});

class SupabaseAccountService implements AccountService {
  SupabaseAccountService(
    this._client,
    this._config, {
    GoogleIdTokenSource? google,
    IdTokenExchange? exchange,
    SignInNonce Function()? newNonce,
  }) : _google = google ?? PluginGoogleIdTokenSource(),
       _newNonce = newNonce ?? SignInNonce.random {
    _exchange =
        exchange ??
        ({required idToken, required nonce}) => _client.auth.signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
          nonce: nonce,
        );
  }

  final SupabaseClient _client;
  final CloudConfig _config;
  final GoogleIdTokenSource _google;
  final SignInNonce Function() _newNonce;
  late final IdTokenExchange _exchange;

  /// One nonce per app run: google_sign_in takes the nonce in initialize,
  /// which may be called only once.
  SignInNonce? _nonce;

  @override
  AccountState get current => _from(_client.auth.currentUser);

  @override
  Stream<AccountState> get changes =>
      _client.auth.onAuthStateChange.map((e) => _from(e.session?.user));

  static AccountState _from(User? u) =>
      u == null ? const SignedOut() : SignedIn(userId: u.id, email: u.email);

  @override
  Future<void> signInWithGoogle() async {
    var nonce = _nonce;
    if (nonce == null) {
      nonce = _newNonce();
      await _google.initialize(
        serverClientId: _config.googleWebClientId,
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? _config.googleIosClientId
            : null,
        nonce: nonce.hashed,
      );
      _nonce = nonce;
    }
    final idToken = await _google.idToken();
    if (idToken == null) {
      throw const AuthException('Google did not return an ID token');
    }
    await _exchange(idToken: idToken, nonce: nonce.raw);
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
    if (_nonce != null) await _google.signOut();
  }
}

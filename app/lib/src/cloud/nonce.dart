import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// A sign-in nonce. Google puts [hashed] into the ID token it issues;
/// Supabase receives [raw], hashes it the same way and refuses the token
/// unless the two match. An ID token taken from elsewhere then cannot be
/// used without the raw value, which stays on the phone.
class SignInNonce {
  SignInNonce._(this.raw) : hashed = sha256OfText(raw);

  /// 32 random bytes from a secure source, base64url without padding.
  factory SignInNonce.random([Random? random]) {
    final r = random ?? Random.secure();
    final bytes = List<int>.generate(32, (_) => r.nextInt(256));
    return SignInNonce._(base64Url.encode(bytes).replaceAll('=', ''));
  }

  final String raw;

  /// Lowercase hex SHA-256 of [raw], the form Supabase compares against.
  final String hashed;

  static String sha256OfText(String text) =>
      sha256.convert(utf8.encode(text)).toString();
}

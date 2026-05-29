import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/cloud/account.dart';
import 'package:remindam/src/cloud/cloud_config.dart';
import 'package:remindam/src/cloud/nonce.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _config = CloudConfig(
  supabaseUrl: 'https://example.invalid',
  publishableKey: 'sb_publishable_test',
  googleWebClientId: 'web-client',
  googleIosClientId: 'ios-client',
  statementBaseUrl: CloudConfig.defaultStatementBaseUrl,
);

class _FakeGoogle implements GoogleIdTokenSource {
  _FakeGoogle(this.token);
  String? token;
  final initCalls =
      <({String serverClientId, String? clientId, String nonce})>[];

  @override
  Future<void> initialize({
    required String serverClientId,
    String? clientId,
    required String nonce,
  }) async => initCalls.add((
    serverClientId: serverClientId,
    clientId: clientId,
    nonce: nonce,
  ));

  @override
  Future<String?> idToken() async => token;

  @override
  Future<void> signOut() async {}
}

void main() {
  group('SignInNonce', () {
    test('raw is 43 base64url characters from 32 random bytes', () {
      final n = SignInNonce.random();
      expect(n.raw, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
    });

    test('hashed is the lowercase hex SHA-256 of the raw value', () {
      final n = SignInNonce.random(Random(7));
      expect(n.hashed, sha256.convert(utf8.encode(n.raw)).toString());
      expect(n.hashed, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(n.hashed, isNot(n.raw));
    });

    test('known value', () {
      expect(
        SignInNonce.sha256OfText('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('values differ between calls', () {
      final seen = {for (var i = 0; i < 100; i++) SignInNonce.random().raw};
      expect(seen, hasLength(100));
    });
  });

  group('SupabaseAccountService.signInWithGoogle', () {
    late SupabaseClient client;
    late _FakeGoogle google;
    late List<({String idToken, String nonce})> exchanged;
    late SupabaseAccountService service;
    var nonces = 0;

    setUp(() {
      client = SupabaseClient('https://example.invalid', 'sb_publishable_test');
      google = _FakeGoogle('id-token-1');
      exchanged = [];
      nonces = 0;
      service = SupabaseAccountService(
        client,
        _config,
        google: google,
        exchange: ({required idToken, required nonce}) async =>
            exchanged.add((idToken: idToken, nonce: nonce)),
        newNonce: () {
          nonces++;
          return SignInNonce.random();
        },
      );
    });

    tearDown(() => client.dispose());

    test('Google gets the hash, Supabase gets the raw value', () async {
      await service.signInWithGoogle();

      expect(google.initCalls, hasLength(1));
      expect(exchanged, hasLength(1));
      final hashed = google.initCalls.single.nonce;
      final raw = exchanged.single.nonce;
      expect(exchanged.single.idToken, 'id-token-1');
      expect(hashed, SignInNonce.sha256OfText(raw));
      expect(google.initCalls.single.serverClientId, 'web-client');
    });

    test(
      'initializes once and keeps the same nonce for later sign-ins',
      () async {
        await service.signInWithGoogle();
        google.token = 'id-token-2';
        await service.signInWithGoogle();

        expect(google.initCalls, hasLength(1));
        expect(nonces, 1);
        expect(exchanged.map((e) => e.nonce).toSet(), hasLength(1));
        expect(
          google.initCalls.single.nonce,
          SignInNonce.sha256OfText(exchanged.last.nonce),
        );
      },
    );

    test('passes the iOS client ID only on iOS', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await service.signInWithGoogle();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
      expect(google.initCalls.single.clientId, 'ios-client');
    });

    test('passes no client ID on Android', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await service.signInWithGoogle();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
      expect(google.initCalls.single.clientId, isNull);
    });

    test('a missing ID token fails before Supabase is called', () async {
      google.token = null;
      await expectLater(
        service.signInWithGoogle(),
        throwsA(isA<AuthException>()),
      );
      expect(exchanged, isEmpty);
    });

    test('a failed initialize is retried with a new nonce', () async {
      final failing = _FailingOnceGoogle('id-token-1');
      final s = SupabaseAccountService(
        client,
        _config,
        google: failing,
        exchange: ({required idToken, required nonce}) async =>
            exchanged.add((idToken: idToken, nonce: nonce)),
      );
      await expectLater(s.signInWithGoogle(), throwsA(isA<StateError>()));
      await s.signInWithGoogle();
      expect(failing.initCalls, hasLength(2));
      expect(
        failing.initCalls.last.nonce,
        SignInNonce.sha256OfText(exchanged.single.nonce),
      );
    });
  });
}

class _FailingOnceGoogle extends _FakeGoogle {
  _FailingOnceGoogle(super.token);
  var _failed = false;

  @override
  Future<void> initialize({
    required String serverClientId,
    String? clientId,
    required String nonce,
  }) async {
    await super.initialize(
      serverClientId: serverClientId,
      clientId: clientId,
      nonce: nonce,
    );
    if (!_failed) {
      _failed = true;
      throw StateError('plugin not ready');
    }
  }
}

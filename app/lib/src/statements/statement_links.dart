import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../ledger/ledger_db.dart';
import '../sync/sync_server.dart';

/// A new statement token: 32 bytes from the platform's secure random
/// generator, base64url without padding (43 characters, 256 bits).
String newStatementToken([Random? random]) {
  final r = random ?? Random.secure();
  final bytes = List<int>.generate(32, (_) => r.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// The value the server stores: SHA-256 of the token's UTF-8 bytes, which
/// matches `extensions.digest(p_token, 'sha256')` in get_statement.
List<int> statementTokenHash(String token) =>
    sha256.convert(utf8.encode(token)).bytes;

String statementUrl(String base, String token) => '$base#$token';

/// Creates, shares and turns off statement links for customers.
class StatementLinks {
  StatementLinks(
    this._db,
    this._server,
    this._baseUrl, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final LedgerDb _db;
  final SyncServer _server;
  final String _baseUrl;
  final DateTime Function() _clock;

  /// Makes a new link and turns off any earlier link for the customer. The
  /// customer must already be on the server.
  Future<String> create(String customerId, {required bool shareNotes}) async {
    final token = newStatementToken();
    await _server.createStatementLink(
      customerId,
      statementTokenHash(token),
      shareNotes: shareNotes,
    );
    await _db
        .into(_db.statementTokens)
        .insertOnConflictUpdate(
          StatementTokensCompanion.insert(
            customerId: customerId,
            token: token,
            shareNotes: shareNotes,
            createdAt: _clock().toUtc().millisecondsSinceEpoch,
          ),
        );
    return statementUrl(_baseUrl, token);
  }

  Future<void> revoke(String customerId) async {
    await _server.revokeStatementLinks(customerId);
    await (_db.delete(
      _db.statementTokens,
    )..where((t) => t.customerId.equals(customerId))).go();
  }
}

/// The saved link for a customer, if any.
Stream<String?> watchStatementUrl(
  LedgerDb db,
  String base,
  String customerId,
) =>
    (db.select(db.statementTokens)
          ..where((t) => t.customerId.equals(customerId)))
        .watchSingleOrNull()
        .map((t) => t == null ? null : statementUrl(base, t.token));

/// True when this customer or any of their entries still waits to sync, so
/// a statement on the website would be missing something.
Stream<bool> watchHasUnsynced(LedgerDb db, String customerId) => db
    .customSelect(
      "SELECT EXISTS (SELECT 1 FROM outbox o WHERE (o.kind = 'customer.upsert' AND o.entity_id = ?1) "
      "OR (o.kind = 'entry.insert' AND o.entity_id IN (SELECT id FROM entries WHERE customer_id = ?1))) AS p",
      variables: [Variable(customerId)],
      readsFrom: {db.outbox, db.entries},
    )
    .watchSingle()
    .map((r) => r.read<bool>('p'));

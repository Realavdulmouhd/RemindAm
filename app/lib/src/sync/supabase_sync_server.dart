import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'sync_server.dart';

/// Calls the database functions in supabase/migrations. Every request runs
/// as the signed-in owner; the database checks ownership itself.
class SupabaseSyncServer implements SyncServer {
  SupabaseSyncServer(this._client);

  final SupabaseClient _client;

  Future<T> _call<T>(Future<T> Function() request) async {
    if (_client.auth.currentSession == null) throw const SyncSignedOut();
    try {
      return await request().timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const SyncOffline();
    } on SocketException {
      throw const SyncOffline();
    } on AuthException {
      throw const SyncSignedOut();
    } on PostgrestException catch (e) {
      throw _map(e);
    }
  }

  /// Maps SQLSTATE codes raised by the functions to sync failures. The
  /// message is a short server reason, never record contents.
  static SyncFailure _map(PostgrestException e) {
    if (e.code == 'PGRST301' || e.code == '28000' || e.code == '401') {
      return const SyncSignedOut();
    }
    if (e.message.contains('already has a different shop')) {
      return const SyncAccountHasOtherBook();
    }
    if (e.code != null && e.code!.startsWith('5')) return const SyncOffline();
    return SyncRejected(e.message);
  }

  @override
  Future<bool> pushShop(Map<String, Object?> shop) => _call(() async {
    final r = await _client.rpc<Map<String, dynamic>>(
      'push_shop',
      params: {'p': shop},
    );
    return r['applied'] == true;
  });

  @override
  Future<bool> pushCustomer(Map<String, Object?> customer) => _call(() async {
    final r = await _client.rpc<Map<String, dynamic>>(
      'push_customer',
      params: {'p': customer},
    );
    return r['applied'] == true;
  });

  @override
  Future<void> pushEntries(String shopId, List<Map<String, Object?>> entries) =>
      _call(
        () => _client.rpc<void>(
          'push_entries',
          params: {'p_shop': shopId, 'p': entries},
        ),
      );

  @override
  Future<PullPage> pullChanges(String shopId, int after, {int limit = 500}) =>
      _call(() async {
        final r = await _client.rpc<Map<String, dynamic>>(
          'pull_changes',
          params: {'p_shop': shopId, 'p_after': after, 'p_limit': limit},
        );
        List<Map<String, Object?>> rows(Object? v) => [
          for (final x in (v as List? ?? const []))
            Map<String, Object?>.from(x as Map),
        ];
        return PullPage(
          shop: r['shop'] == null
              ? null
              : Map<String, Object?>.from(r['shop'] as Map),
          customers: rows(r['customers']),
          entries: rows(r['entries']),
          cursor: (r['cursor'] as num).toInt(),
          hasMore: r['hasMore'] == true,
        );
      });

  @override
  Future<Map<String, Object?>?> myShop() => _call(() async {
    final r = await _client.rpc<Map<String, dynamic>?>('my_shop');
    return r == null ? null : Map<String, Object?>.from(r);
  });

  @override
  Future<void> createStatementLink(
    String customerId,
    List<int> tokenSha256, {
    required bool shareNotes,
  }) => _call(
    () => _client.rpc<void>(
      'create_statement_link',
      params: {
        'p_customer': customerId,
        // PostgREST accepts bytea as a hex literal.
        'p_token_hash':
            '\\x${tokenSha256.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}',
        'p_share_notes': shareNotes,
      },
    ),
  );

  @override
  Future<void> revokeStatementLinks(String customerId) => _call(
    () => _client.rpc<void>(
      'revoke_statement_links',
      params: {'p_customer': customerId},
    ),
  );
}

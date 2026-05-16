/// What the phone needs from the cloud. The Supabase implementation calls
/// the database functions in supabase/migrations; tests use a fake that
/// follows the same rules.
abstract interface class SyncServer {
  /// Returns false if the server kept a newer version.
  Future<bool> pushShop(Map<String, Object?> shop);
  Future<bool> pushCustomer(Map<String, Object?> customer);

  /// Inserts entries in one server transaction. Entries the server already
  /// holds are skipped.
  Future<void> pushEntries(String shopId, List<Map<String, Object?>> entries);
  Future<PullPage> pullChanges(String shopId, int after, {int limit = 500});

  /// The signed-in owner's shop (snake_case fields, as pulled), or null
  /// when the account has no book in the cloud yet.
  Future<Map<String, Object?>?> myShop();
  Future<void> createStatementLink(
    String customerId,
    List<int> tokenSha256, {
    required bool shareNotes,
  });
  Future<void> revokeStatementLinks(String customerId);
}

class PullPage {
  const PullPage({
    required this.shop,
    required this.customers,
    required this.entries,
    required this.cursor,
    required this.hasMore,
  });

  final Map<String, Object?>? shop;
  final List<Map<String, Object?>> customers;
  final List<Map<String, Object?>> entries;
  final int cursor;
  final bool hasMore;
}

/// Why a sync attempt stopped. The engine never deletes local records for
/// any of these.
sealed class SyncFailure implements Exception {
  const SyncFailure(this.message);
  final String message;
  @override
  String toString() => '$runtimeType: $message';
}

/// No connection, timeout or server unavailable. Retry later.
class SyncOffline extends SyncFailure {
  const SyncOffline() : super('No connection to the cloud');
}

/// The session expired and could not be refreshed. Sign in again.
class SyncSignedOut extends SyncFailure {
  const SyncSignedOut() : super('Sign in again to sync');
}

/// The phone's book is linked to a different account than the one signed in.
class SyncWrongAccount extends SyncFailure {
  const SyncWrongAccount()
    : super(
        'This book belongs to a different account. Sign in with that account to sync it.',
      );
}

/// The signed-in account already holds another shop's book in the cloud.
class SyncAccountHasOtherBook extends SyncFailure {
  const SyncAccountHasOtherBook()
    : super(
        'This account already has a different book in the cloud. Records on this phone were not changed.',
      );
}

/// The signed-in account has no book in the cloud to restore.
class SyncNoCloudBook extends SyncFailure {
  const SyncNoCloudBook()
    : super('No book was found in the cloud for this Google account.');
}

/// The server refused a record. Needs attention; nothing is retried blindly.
class SyncRejected extends SyncFailure {
  const SyncRejected(super.message);
}

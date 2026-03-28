import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/account.dart';
import '../providers.dart';
import 'sync_engine.dart';
import 'sync_server.dart';

enum SyncPhase { localOnly, idle, syncing, failed }

class SyncStatus {
  const SyncStatus({required this.phase, this.lastSyncedAt, this.failure});
  final SyncPhase phase;
  final DateTime? lastSyncedAt;
  final SyncFailure? failure;

  SyncStatus copyWith({
    SyncPhase? phase,
    DateTime? lastSyncedAt,
    SyncFailure? failure,
    bool clearFailure = false,
  }) => SyncStatus(
    phase: phase ?? this.phase,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    failure: clearFailure ? null : (failure ?? this.failure),
  );
}

/// Delay before retry number [attempt] (1, 2, ...): 30 s doubling to a
/// 15-minute cap, with up to 20 % random spread so many phones do not retry
/// at the same moment.
Duration retryDelay(int attempt, [Random? random]) {
  final base = min(30 * pow(2, attempt - 1).toInt(), 15 * 60);
  final spread = (random ?? Random()).nextDouble() * 0.2 * base;
  return Duration(milliseconds: ((base + spread) * 1000).round());
}

/// Runs sync when the app opens, after local changes (a few seconds later,
/// so quick entries are grouped), and on a backoff timer after failures.
/// Sync state is separate from backup: a green "Synced" says the cloud copy
/// matches, not that an independent backup exists.
class SyncController extends Notifier<SyncStatus> {
  Timer? _timer;
  int _failures = 0;
  bool _running = false;

  @override
  SyncStatus build() {
    ref.onDispose(() => _timer?.cancel());
    final account = ref.watch(accountStateProvider).value;
    if (account is! SignedIn) {
      return const SyncStatus(phase: SyncPhase.localOnly);
    }
    // Re-run shortly after the outbox grows.
    ref.listen(pendingCountProvider, (prev, next) {
      if ((next.value ?? 0) > (prev?.value ?? 0)) {
        _schedule(const Duration(seconds: 5));
      }
    });
    _schedule(Duration.zero);
    return const SyncStatus(phase: SyncPhase.idle);
  }

  void _schedule(Duration after) {
    _timer?.cancel();
    _timer = Timer(after, () => unawaited(syncNow()));
  }

  Future<void> syncNow() async {
    final account = ref.read(accountStateProvider).value;
    final server = ref.read(syncServerProvider);
    if (account is! SignedIn || server == null || _running) return;
    _running = true;
    state = state.copyWith(phase: SyncPhase.syncing);
    try {
      await SyncEngine(ref.read(ledgerDbProvider), server).run(account.userId);
      _failures = 0;
      state = SyncStatus(phase: SyncPhase.idle, lastSyncedAt: DateTime.now());
    } on SyncFailure catch (f) {
      _failures++;
      state = state.copyWith(phase: SyncPhase.failed, failure: f);
      // Retry by itself only when waiting can help.
      if (f is SyncOffline) _schedule(retryDelay(_failures));
    } finally {
      _running = false;
    }
  }
}

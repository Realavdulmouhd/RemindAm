import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../format/lagos_time.dart';
import '../providers.dart';
import '../sync/sync_controller.dart';

/// Where the book is, in a few words. It reports sync, never backup: a
/// synced book has a cloud copy, which is not an independent backup.
class LocalStatusChip extends ConsumerWidget {
  const LocalStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = LedgerColors.of(context);
    final status = ref.watch(syncControllerProvider);
    final pending = ref.watch(pendingCountProvider).value ?? 0;
    final (IconData icon, String text, String spoken) = switch (status.phase) {
      SyncPhase.localOnly => (
        Icons.smartphone,
        'This phone only',
        'Records are saved on this phone only.',
      ),
      SyncPhase.syncing => (Icons.sync, 'Syncing…', 'Syncing with the cloud.'),
      SyncPhase.failed => (
        Icons.sync_problem,
        'Sync failed',
        'Sync failed. Records are safe on this phone.',
      ),
      SyncPhase.idle when pending > 0 => (
        Icons.cloud_upload_outlined,
        'Waiting to sync ($pending)',
        '$pending changes waiting to sync.',
      ),
      SyncPhase.idle => (
        Icons.cloud_done_outlined,
        status.lastSyncedAt == null
            ? 'Synced'
            : 'Synced ${formatLagosTime(status.lastSyncedAt!)}',
        'Synced with the cloud.',
      ),
    };
    final color = status.phase == SyncPhase.failed
        ? Theme.of(context).colorScheme.error
        : c.inkMuted;
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: RaSpace.sm,
          vertical: RaSpace.xs,
        ),
        decoration: BoxDecoration(
          border: Border.all(
            color: status.phase == SyncPhase.failed ? color : c.rule,
          ),
          borderRadius: BorderRadius.circular(RaRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(text, style: TextStyle(fontSize: 12, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../cloud/account.dart';
import '../design/tokens.dart';
import '../format/lagos_time.dart';
import '../providers.dart';
import '../sync/sync_controller.dart';

/// Settings rows for the owner account and cloud sync.
class AccountSection extends ConsumerStatefulWidget {
  const AccountSection({super.key});

  @override
  ConsumerState<AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends ConsumerState<AccountSection> {
  bool _busy = false;

  Future<void> _signIn() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(accountServiceProvider)!.signInWithGoogle();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Sign-in did not finish. Your book is unchanged. (${e.runtimeType})',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    final pending = ref.read(pendingCountProvider).value ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: Text(
          'Your book stays on this phone. '
          '${pending > 0 ? '$pending ${pending == 1 ? 'change is' : 'changes are'} not synced yet and will wait until you sign in again with the same account.' : 'Changes you make while signed out wait until you sign in again.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(accountServiceProvider)!.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final account =
        ref.watch(accountStateProvider).value ?? const AccountUnavailable();
    final status = ref.watch(syncControllerProvider);
    switch (account) {
      case AccountUnavailable():
        return ListTile(
          leading: const Icon(Icons.cloud_off_outlined),
          title: const Text('Owner account and cloud sync'),
          subtitle: Text(
            'Not available in this version of the app',
            style: TextStyle(color: c.inkMuted),
          ),
        );
      case SignedOut():
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ListTile(
              leading: Icon(Icons.account_circle_outlined),
              title: Text('Owner account'),
              subtitle: Text(
                'Sign in to keep a cloud copy of your book and share statement links. '
                'Your book keeps working without an account.',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: RaSpace.lg),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(RaSpace.touch),
                ),
                onPressed: _busy ? null : _signIn,
                icon: const Icon(Icons.login),
                label: const Text('Sign in with Google'),
              ),
            ),
          ],
        );
      case SignedIn(:final email):
        final line = switch (status.phase) {
          SyncPhase.syncing => 'Syncing…',
          SyncPhase.failed => status.failure?.message ?? 'Sync failed',
          _ =>
            status.lastSyncedAt == null
                ? 'Not synced yet'
                : 'Last synced ${formatLagosDateTime(status.lastSyncedAt!)}',
        };
        return Column(
          children: [
            ListTile(
              leading: const Icon(Icons.account_circle),
              title: Text(email ?? 'Signed in'),
              subtitle: Text(line),
            ),
            ListTile(
              leading: const Icon(Icons.sync),
              title: const Text('Sync now'),
              onTap: status.phase == SyncPhase.syncing
                  ? null
                  : () => ref.read(syncControllerProvider.notifier).syncNow(),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: _signOut,
            ),
          ],
        );
    }
  }
}

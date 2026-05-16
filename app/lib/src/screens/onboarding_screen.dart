import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../cloud/account.dart';
import '../design/tokens.dart';
import '../providers.dart';
import '../sync/sync_server.dart';
import '../widgets/form_sheet.dart';
import '../design/brand_mark.dart';
import 'backup_sheets.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _error;
  bool _saving = false;
  bool _restoring = false;
  String? _restoreError;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(ledgerRepositoryProvider)
          .createShop(name: _name.text, phone: _phone.text);
    } catch (e) {
      if (mounted) setState(() => _error = saveFailureMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Signs in if needed, then pulls the owner's cloud book onto this empty
  /// phone. No new shop is created; a failure leaves the phone as it was.
  Future<void> _restoreFromCloud() async {
    final account = ref.read(accountServiceProvider);
    final server = ref.read(syncServerProvider);
    if (account == null || server == null || _restoring) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _restoring = true;
      _restoreError = null;
    });
    try {
      if (account.current is! SignedIn) await account.signInWithGoogle();
      final signedIn = account.current;
      if (signedIn is! SignedIn) {
        throw const SyncSignedOut();
      }
      final book = await ref
          .read(ledgerDbProvider.notifier)
          .restoreFromCloud(server: server, accountId: signedIn.userId);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Restored ${book.shopName}: ${_count(book.customers, 'customer')} and ${_count(book.entries, 'entry', 'entries')}.',
          ),
        ),
      );
    } on SyncNoCloudBook {
      _setRestoreError(
        'No book was found in the cloud for this Google account. Check you chose the account you used before, or start a new book below.',
      );
    } on SyncOffline {
      _setRestoreError(
        'No connection. Restoring needs the internet. Nothing on this phone changed.',
      );
    } on SyncFailure catch (e) {
      _setRestoreError('${e.message} Nothing on this phone changed.');
    } catch (e) {
      _setRestoreError(
        'Restore did not finish. Nothing on this phone changed. (${e.runtimeType})',
      );
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  void _setRestoreError(String message) {
    if (mounted) setState(() => _restoreError = message);
  }

  static String _count(int n, String one, [String? many]) =>
      '$n ${n == 1 ? one : (many ?? '${one}s')}';

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final cloud = ref.watch(accountServiceProvider) != null;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(RaSpace.xl),
          children: [
            const SizedBox(height: RaSpace.lg),
            Row(
              children: [
                const BrandMark(size: 44),
                const SizedBox(width: RaSpace.md),
                Flexible(
                  child: Text(
                    'RemindAm',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: RaSpace.xl),
            Text(
              'Start your credit book',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: RaSpace.sm),
            Text(
              'Record what customers owe and what they pay. It works without internet.',
              style: TextStyle(color: c.inkMuted),
            ),
            const SizedBox(height: RaSpace.xl),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Shop name'),
            ),
            const SizedBox(height: RaSpace.lg),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Shop phone (optional)',
              ),
              onSubmitted: (_) => _start(),
            ),
            if (_error != null) FormError(_error!),
            const SizedBox(height: RaSpace.xl),
            SaveButton(
              label: 'Start my book',
              onPressed: _saving ? null : _start,
            ),
            const SizedBox(height: RaSpace.lg),
            Container(
              padding: const EdgeInsets.all(RaSpace.lg),
              decoration: BoxDecoration(
                border: Border.all(color: c.rule),
                borderRadius: BorderRadius.circular(RaRadius.md),
              ),
              child: Text(
                'Your book is saved on this phone. Export a copy from Settings to keep it safe if the phone '
                'is lost or the app is deleted.',
                style: TextStyle(color: c.inkMuted),
              ),
            ),
            const SizedBox(height: RaSpace.md),
            TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(RaSpace.touch),
              ),
              onPressed: () => startRestore(context, ref),
              icon: const Icon(Icons.settings_backup_restore),
              label: const Text('I have a RemindAm book file'),
            ),
            if (cloud) ...[
              TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(RaSpace.touch),
                ),
                onPressed: _restoring || _saving ? null : _restoreFromCloud,
                icon: _restoring
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_download_outlined),
                label: Text(
                  _restoring
                      ? 'Restoring your book…'
                      : 'Sign in to restore my book',
                ),
              ),
              Text(
                'For a book you synced on another phone. Uses the Google account you signed in with there.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.inkMuted, fontSize: 13),
              ),
              if (_restoreError != null) FormError(_restoreError!),
            ],
          ],
        ),
      ),
    );
  }
}

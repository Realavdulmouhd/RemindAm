import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../cloud/account.dart';
import '../design/tokens.dart';
import '../ledger/models.dart';
import '../providers.dart';
import '../widgets/form_sheet.dart';

/// Statement link controls on the customer page. Shown only when signed in,
/// because statements come from the cloud copy.
class StatementSection extends ConsumerWidget {
  const StatementSection({super.key, required this.customer});
  final CustomerSummary customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(accountStateProvider).value is! SignedIn) {
      return const SizedBox.shrink();
    }
    final c = LedgerColors.of(context);
    final url = ref.watch(statementUrlProvider(customer.id)).value;
    final unsynced = ref.watch(hasUnsyncedProvider(customer.id)).value ?? true;
    return Padding(
      padding: const EdgeInsets.only(top: RaSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (url == null)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(RaSpace.touch),
              ),
              onPressed: unsynced ? null : () => _create(context, ref),
              icon: const Icon(Icons.link),
              label: const Text('Create statement link'),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(RaSpace.touch),
                    ),
                    onPressed: () =>
                        SharePlus.instance.share(ShareParams(text: url)),
                    icon: const Icon(Icons.share),
                    label: const Text('Share statement'),
                  ),
                ),
                const SizedBox(width: RaSpace.sm),
                TextButton(
                  onPressed: () => _revoke(context, ref),
                  child: const Text('Turn off link'),
                ),
              ],
            ),
          if (unsynced)
            Padding(
              padding: const EdgeInsets.only(top: RaSpace.xs),
              child: Text(
                'Some of this customer’s records are not synced yet. Sync first so the statement is complete.',
                style: TextStyle(color: c.inkMuted, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final shareNotes = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => const _CreateLinkSheet(),
    );
    if (shareNotes == null) return;
    try {
      await ref
          .read(statementLinksProvider)!
          .create(customer.id, shareNotes: shareNotes);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Statement link ready. Share it from this page.'),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Could not create the link. Check your connection. (${e.runtimeType})',
          ),
        ),
      );
    }
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(statementLinksProvider)!.revoke(customer.id);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Link turned off. Anyone who has it can no longer open it.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Could not turn off the link. Check your connection. (${e.runtimeType})',
          ),
        ),
      );
    }
  }
}

class _CreateLinkSheet extends StatefulWidget {
  const _CreateLinkSheet();

  @override
  State<_CreateLinkSheet> createState() => _CreateLinkSheetState();
}

class _CreateLinkSheetState extends State<_CreateLinkSheet> {
  bool _notes = false;

  @override
  Widget build(BuildContext context) => FormSheetLayout(
    action: SaveButton(
      label: 'Create link',
      onPressed: () => Navigator.of(context).pop(_notes),
    ),
    children: [
      Text('Statement link', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: RaSpace.md),
      const Text(
        'The link shows this customer’s balance and history as last synced. Anyone who has the link can '
        'open it, so the customer could forward it. You can turn it off at any time; a new link replaces '
        'the old one.',
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _notes,
        onChanged: (v) => setState(() => _notes = v),
        title: const Text('Show my notes on the statement'),
        subtitle: const Text('Off by default. Notes may be private.'),
      ),
    ],
  );
}

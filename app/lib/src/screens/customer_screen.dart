import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../format/lagos_time.dart';
import '../ledger/models.dart';
import '../providers.dart';
import '../widgets/balance_text.dart';
import '../widgets/entry_tile.dart';
import 'add_entry_sheet.dart';
import 'correction_sheet.dart';
import 'reminder_sheet.dart';
import 'statement_section.dart';
import 'customer_form_sheet.dart';

class CustomerScreen extends ConsumerWidget {
  const CustomerScreen({super.key, required this.customerId});
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = LedgerColors.of(context);
    final customer = ref.watch(customerProvider(customerId)).value;
    final entries =
        ref.watch(entriesProvider(customerId)).value ?? const <LedgerEntry>[];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          customer?.name ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        backgroundColor: Colors.transparent,
        actions: [
          if (customer != null)
            IconButton(
              tooltip: 'Edit customer',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showCustomerForm(context, existing: customer),
            ),
        ],
      ),
      body: customer == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(RaSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (customer.phone != null)
                        Text(
                          customer.phone!,
                          style: TextStyle(color: c.inkMuted),
                        ),
                      const SizedBox(height: RaSpace.sm),
                      BalanceLabel(
                        customer.balanceKobo,
                        large: true,
                        alignStart: true,
                      ),
                      const SizedBox(height: RaSpace.xl),
                      Row(
                        children: [
                          Expanded(
                            child: EntryTypeButton(
                              type: EntryType.credit,
                              onPressed: () => showAddEntrySheet(
                                context,
                                initial: EntryType.credit,
                                customerId: customerId,
                              ),
                            ),
                          ),
                          const SizedBox(width: RaSpace.md),
                          Expanded(
                            child: EntryTypeButton(
                              type: EntryType.paid,
                              onPressed: () => showAddEntrySheet(
                                context,
                                initial: EntryType.paid,
                                customerId: customerId,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: RaSpace.md),
                      _ReminderRow(customer: customer),
                      StatementSection(customer: customer),
                      const SizedBox(height: RaSpace.lg),
                      Text(
                        'History',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
                if (entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: RaSpace.lg),
                    child: Text(
                      'No entries yet.',
                      style: TextStyle(color: c.inkMuted),
                    ),
                  ),
                for (final e in entries) ...[
                  EntryTile(
                    entry: e,
                    onTap: e.canCorrect
                        ? () => showCorrectionSheet(context, e)
                        : null,
                  ),
                  Divider(height: 1, indent: RaSpace.lg, color: c.rule),
                ],
                const SizedBox(height: RaSpace.listEnd),
              ],
            ),
    );
  }
}

class _ReminderRow extends ConsumerWidget {
  const _ReminderRow({required this.customer});
  final CustomerSummary customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(lastReminderProvider(customer.id)).value;
    final c = LedgerColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(RaSpace.touch),
          ),
          onPressed: () => showReminderSheet(context, customer),
          icon: const Icon(Icons.chat_outlined),
          label: const Text('Remind on WhatsApp'),
        ),
        if (last != null)
          Padding(
            padding: const EdgeInsets.only(top: RaSpace.xs),
            child: Text(
              'WhatsApp last opened ${formatLagosDateTime(last)}',
              style: TextStyle(color: c.inkMuted, fontSize: 13),
            ),
          ),
      ],
    );
  }
}

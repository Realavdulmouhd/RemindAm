import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../ledger/models.dart';
import '../providers.dart';
import '../widgets/balance_text.dart';
import '../widgets/entry_tile.dart';
import 'add_entry_sheet.dart';
import 'correction_sheet.dart';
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
                      const SizedBox(height: RaSpace.xl),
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

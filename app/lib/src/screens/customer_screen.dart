import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../dev/fixtures.dart';
import '../widgets/balance_text.dart';
import 'add_entry_sheet.dart';

class CustomerScreen extends StatelessWidget {
  const CustomerScreen({super.key, required this.customer});
  final FixtureCustomer customer;

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(customer.name),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(RaSpace.lg),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: BalanceLabel(customer.balanceKobo, large: true),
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
                    customerName: customer.name,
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
                    customerName: customer.name,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: RaSpace.xl),
          Text('History', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: RaSpace.sm),
          Container(
            padding: const EdgeInsets.all(RaSpace.lg),
            decoration: BoxDecoration(
              border: Border.all(color: c.rule),
              borderRadius: BorderRadius.circular(RaRadius.md),
            ),
            child: Text(
              'The real ledger history, WhatsApp reminders and statements arrive in later milestones. '
              'This screen shows demo data only.',
              style: TextStyle(color: c.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

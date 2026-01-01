import 'package:material_ui/material_ui.dart';

import '../format/lagos_time.dart';
import '../ledger/models.dart';
import '../screens/customer_screen.dart';
import 'balance_text.dart';
import 'ledger_row.dart';

class CustomerRow extends StatelessWidget {
  const CustomerRow(this.customer, {super.key});
  final CustomerSummary customer;

  @override
  Widget build(BuildContext context) {
    final last = customer.lastRecordedAt;
    return LedgerRow(
      title: Text(customer.name),
      subtitle: Text(
        last == null ? 'No entries yet' : 'Last entry ${formatLagosDate(last)}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: BalanceLabel(
        customer.balanceKobo,
        alignStart: useStackedLayout(context),
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CustomerScreen(customerId: customer.id),
        ),
      ),
    );
  }
}

/// Filters by a case-insensitive substring of the name.
List<CustomerSummary> filterCustomers(List<CustomerSummary> all, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return all;
  return all.where((c) => c.name.toLowerCase().contains(q)).toList();
}

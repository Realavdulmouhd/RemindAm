import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../ledger/models.dart';
import '../providers.dart';
import '../widgets/customer_row.dart';
import 'customer_form_sheet.dart';

/// Alphabetical, searchable directory. Opens the same Customer screen.
class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final all = ref.watch(customersProvider).value ?? const <CustomerSummary>[];
    final shown = [...filterCustomers(all, _query)]
      ..sort((a, b) {
        final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return byName != 0 ? byName : a.id.compareTo(b.id);
      });
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customers'),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Add customer',
            icon: const Icon(Icons.person_add_alt),
            onPressed: () => showCustomerForm(context),
          ),
        ],
      ),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: RaSpace.lg,
              vertical: RaSpace.sm,
            ),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search by name',
              ),
            ),
          ),
          if (all.isEmpty)
            const Padding(
              padding: EdgeInsets.all(RaSpace.xl),
              child: Text('No customers yet.', textAlign: TextAlign.center),
            ),
          for (final x in shown) ...[
            CustomerRow(x),
            Divider(height: 1, indent: RaSpace.lg, color: c.rule),
          ],
          const SizedBox(height: RaSpace.listEnd),
        ],
      ),
    );
  }
}

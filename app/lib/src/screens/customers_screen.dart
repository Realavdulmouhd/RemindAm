import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../dev/fixtures.dart';
import 'home_screen.dart';

/// Alphabetical, searchable directory. Opens the same Customer screen.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final shown = [...fixtureCustomers]
      ..retainWhere((x) => x.name.toLowerCase().contains(_query.toLowerCase()))
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customers'),
        backgroundColor: Colors.transparent,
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
          for (final x in shown) ...[
            CustomerRow(x),
            Divider(height: 1, indent: RaSpace.lg, color: c.rule),
          ],
        ],
      ),
    );
  }
}

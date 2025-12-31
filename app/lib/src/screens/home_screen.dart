import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../dev/fixtures.dart';
import '../money/kobo.dart';
import '../widgets/balance_text.dart';
import 'customer_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final sorted = [...fixtureCustomers]
      ..sort((a, b) {
        final byBalance = b.balanceKobo.compareTo(a.balanceKobo);
        return byBalance != 0 ? byBalance : a.name.compareTo(b.name);
      });
    final shown = sorted
        .where((x) => x.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    final owed = fixtureCustomers.fold<int>(
      0,
      (s, x) => x.balanceKobo > 0 ? s + x.balanceKobo : s,
    );
    final held = fixtureCustomers.fold<int>(
      0,
      (s, x) => x.balanceKobo < 0 ? s - x.balanceKobo : s,
    );

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverSafeArea(
            bottom: false,
            sliver: SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                RaSpace.lg,
                RaSpace.lg,
                RaSpace.lg,
                0,
              ),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          fixtureShopName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const _SyncChip(),
                    ],
                  ),
                  const SizedBox(height: RaSpace.xl),
                  Text(
                    'Total owed to you',
                    style: TextStyle(color: c.inkMuted, fontSize: 14),
                  ),
                  Semantics(
                    label: 'Total owed to you ${formatKobo(owed)}',
                    excludeSemantics: true,
                    child: Text(
                      formatKobo(owed),
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        fontFeatures: tabular,
                        height: 1.1,
                      ),
                    ),
                  ),
                  if (held > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: RaSpace.xs),
                      child: Text(
                        'Customers hold ${formatKobo(held)} credit with you',
                        style: TextStyle(
                          color: c.paid,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const SizedBox(height: RaSpace.xl),
                  TextField(
                    onChanged: (v) => setState(() => _query = v),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Search customers',
                      filled: true,
                      fillColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerLow,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(RaRadius.md),
                        borderSide: BorderSide(color: c.rule),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(RaRadius.md),
                        borderSide: BorderSide(color: c.rule),
                      ),
                    ),
                  ),
                  const SizedBox(height: RaSpace.sm),
                ],
              ),
            ),
          ),
          if (shown.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(RaSpace.xl),
                child: Text(
                  'No customer matches "$_query".',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          SliverList.separated(
            itemCount: shown.length,
            separatorBuilder: (_, _) =>
                Divider(height: 1, indent: RaSpace.lg, color: c.rule),
            itemBuilder: (context, i) => CustomerRow(shown[i]),
          ),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom,
            ),
          ),
        ],
      ),
    );
  }
}

class CustomerRow extends StatelessWidget {
  const CustomerRow(this.customer, {super.key});
  final FixtureCustomer customer;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: 64,
      contentPadding: const EdgeInsets.symmetric(horizontal: RaSpace.lg),
      title: Text(
        customer.name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        customer.lastActivity,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: BalanceLabel(customer.balanceKobo),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CustomerScreen(customer: customer)),
      ),
    );
  }
}

/// Honest status for the prototype: nothing here is stored or synced yet.
class _SyncChip extends StatelessWidget {
  const _SyncChip();

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: RaSpace.sm,
        vertical: RaSpace.xs,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: c.rule),
        borderRadius: BorderRadius.circular(RaRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.science_outlined, size: 14, color: c.inkMuted),
          const SizedBox(width: 4),
          Text(
            'Demo data · not saved',
            style: TextStyle(fontSize: 12, color: c.inkMuted),
          ),
        ],
      ),
    );
  }
}

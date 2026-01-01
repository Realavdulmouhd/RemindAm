import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../ledger/models.dart';
import '../money/kobo.dart';
import '../providers.dart';
import '../widgets/customer_row.dart';
import '../widgets/status_chip.dart';
import 'customer_form_sheet.dart';
import 'customer_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _query = '';

  Future<void> _addCustomer() async {
    final id = await showCustomerForm(context);
    if (id != null && mounted) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => CustomerScreen(customerId: id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final shop = ref.watch(shopProvider).value;
    final totals =
        ref.watch(totalsProvider).value ??
        const ShopTotals(owedToShopKobo: 0, customerCreditKobo: 0);
    final all = ref.watch(customersProvider).value ?? const <CustomerSummary>[];
    final shown = filterCustomers(all, _query);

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
                  Wrap(
                    spacing: RaSpace.sm,
                    runSpacing: RaSpace.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        shop?.name ?? '',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const LocalStatusChip(),
                    ],
                  ),
                  const SizedBox(height: RaSpace.lg),
                  Text(
                    'Total owed to you',
                    style: TextStyle(color: c.inkMuted, fontSize: 14),
                  ),
                  Semantics(
                    label:
                        'Total owed to you ${formatKobo(totals.owedToShopKobo)}',
                    excludeSemantics: true,
                    child: Text(
                      formatKobo(totals.owedToShopKobo),
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        fontFeatures: tabular,
                        height: 1.1,
                      ),
                    ),
                  ),
                  if (totals.customerCreditKobo > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: RaSpace.xs),
                      child: Text(
                        'Customers hold ${formatKobo(totals.customerCreditKobo)} credit with you',
                        style: TextStyle(
                          color: c.paid,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const SizedBox(height: RaSpace.lg),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (v) => setState(() => _query = v),
                          textInputAction: TextInputAction.search,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Search customers',
                          ),
                        ),
                      ),
                      const SizedBox(width: RaSpace.sm),
                      IconButton.filledTonal(
                        tooltip: 'Add customer',
                        constraints: const BoxConstraints.tightFor(
                          width: RaSpace.touch,
                          height: RaSpace.touch,
                        ),
                        onPressed: _addCustomer,
                        icon: const Icon(Icons.person_add_alt),
                      ),
                    ],
                  ),
                  const SizedBox(height: RaSpace.sm),
                ],
              ),
            ),
          ),
          if (all.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(RaSpace.xl),
                child: Column(
                  children: [
                    const Text(
                      'No customers yet.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: RaSpace.md),
                    FilledButton.icon(
                      onPressed: _addCustomer,
                      icon: const Icon(Icons.person_add_alt),
                      label: const Text('Add your first customer'),
                    ),
                  ],
                ),
              ),
            )
          else if (shown.isEmpty)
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
              bottom: MediaQuery.paddingOf(context).bottom + RaSpace.listEnd,
            ),
          ),
        ],
      ),
    );
  }
}

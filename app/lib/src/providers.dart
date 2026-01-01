import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ledger/ledger_db.dart';
import 'ledger/ledger_repository.dart';
import 'ledger/models.dart';

/// Opened in main.dart (or by a test) and supplied with an override.
final ledgerDbProvider = Provider<LedgerDb>(
  (ref) => throw UnimplementedError('ledgerDbProvider must be overridden'),
);

final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(ref.watch(ledgerDbProvider)),
);

final shopProvider = StreamProvider<Shop?>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchShop(),
);

final customersProvider = StreamProvider<List<CustomerSummary>>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchCustomers(),
);

final totalsProvider = StreamProvider<ShopTotals>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchTotals(),
);

final pendingCountProvider = StreamProvider<int>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchPendingCount(),
);

final customerProvider = StreamProvider.family<CustomerSummary?, String>(
  (ref, id) => ref.watch(ledgerRepositoryProvider).watchCustomer(id),
);

final entriesProvider = StreamProvider.family<List<LedgerEntry>, String>(
  (ref, id) => ref.watch(ledgerRepositoryProvider).watchEntries(id),
);

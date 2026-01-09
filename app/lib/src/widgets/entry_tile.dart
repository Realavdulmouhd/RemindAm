import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../format/lagos_time.dart';
import '../ledger/models.dart';
import '../money/kobo.dart';
import '../screens/add_entry_sheet.dart';
import 'amount_text.dart';
import 'ledger_row.dart';

/// One line of a customer's history. Reversed entries stay visible with a
/// strike-through so the book shows what was corrected and when.
class EntryTile extends StatelessWidget {
  const EntryTile({super.key, required this.entry, this.onTap});
  final LedgerEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final e = entry;
    final color = switch (e.type) {
      EntryType.credit => c.credit,
      EntryType.paid => c.paid,
      EntryType.reversal => c.inkMuted,
    };
    final sign = e.effectKobo >= 0 ? '+' : '−';
    final label = switch (e) {
      LedgerEntry(type: EntryType.reversal) => 'Correction',
      LedgerEntry(correctsEntryId: != null) => '${e.type.label} (corrected)',
      _ => e.type.label,
    };
    final subtitle = [
      formatLagosDateTime(e.recordedAt),
      if (e.note != null) e.note!,
      if (e.isReversed) 'Cancelled by a correction',
    ].join(' · ');
    return LedgerRow(
      onTap: onTap,
      leading: Icon(e.type.icon, color: color),
      title: Text(label),
      subtitle: Text(subtitle),
      trailing: Text(
        wrappableAmount('$sign${formatKobo(e.amountKobo)}'),
        textAlign: TextAlign.end,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          fontFeatures: tabular,
          color: e.isReversed
              ? c.inkMuted
              : Theme.of(context).colorScheme.onSurface,
          decoration: e.isReversed ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }
}

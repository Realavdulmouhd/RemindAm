import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../money/kobo.dart';
import 'amount_text.dart';

/// A balance always carries words as well as color:
/// "owes", "settled", or "has credit".
class BalanceLabel extends StatelessWidget {
  const BalanceLabel(
    this.kobo, {
    super.key,
    this.large = false,
    this.alignStart = false,
  });
  final int kobo;
  final bool large;
  final bool alignStart;

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (word, color) = kobo > 0
        ? ('owes', c.credit)
        : kobo < 0
        ? ('has credit', c.paid)
        : ('settled', c.inkMuted);
    final amount = formatKobo(kobo.abs());
    return Semantics(
      label: kobo == 0 ? 'Settled' : '$word $amount',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: alignStart
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            // The large balance wraps at thousands commas instead of
            // overflowing when text is enlarged.
            kobo == 0 ? '₦0' : (large ? wrappableAmount(amount) : amount),
            style: TextStyle(
              fontSize: large ? 34 : 17,
              fontWeight: FontWeight.w700,
              fontFeatures: tabular,
              color: kobo == 0 ? c.inkMuted : scheme.onSurface,
            ),
          ),
          Text(
            word,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

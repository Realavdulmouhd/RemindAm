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
    // Each state has its own words, not just a colour: positive means the
    // customer owes the shop, negative means the shop holds their money.
    final (word, color) = kobo > 0
        ? ('owes you', c.credit)
        : kobo < 0
        ? ('has credit', c.paid)
        : ('settled', c.inkMuted);
    final amount = formatKobo(kobo.abs());
    return Semantics(
      label: kobo > 0
          ? 'Owes you $amount'
          : kobo < 0
          ? 'Has $amount credit with you'
          : 'Settled',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: alignStart
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            // Wraps at thousands commas instead of overflowing when the
            // amount is large or the text size is enlarged.
            kobo == 0 ? '₦0' : wrappableAmount(amount),
            textAlign: alignStart ? TextAlign.start : TextAlign.end,
            style: TextStyle(
              fontSize: large ? 34 : 17,
              fontWeight: FontWeight.w700,
              fontFeatures: tabular,
              color: kobo == 0 ? c.inkMuted : scheme.onSurface,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (kobo == 0) ...[
                Icon(Icons.check_circle_outline, size: 14, color: color),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  word,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

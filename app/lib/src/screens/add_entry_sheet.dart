import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../money/kobo.dart';

enum EntryType { credit, paid }

extension EntryTypeText on EntryType {
  String get label => this == EntryType.credit ? 'Credit' : 'Paid';
  String get hint =>
      this == EntryType.credit ? 'They owe more' : 'They owe less';
  IconData get icon =>
      this == EntryType.credit ? Icons.north_east : Icons.south_west;
}

/// Credit and Paid differ by word, icon and color together.
class EntryTypeButton extends StatelessWidget {
  const EntryTypeButton({
    super.key,
    required this.type,
    required this.onPressed,
    this.selected = true,
  });
  final EntryType type;
  final VoidCallback onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final color = type == EntryType.credit ? c.credit : c.paid;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        foregroundColor: selected
            ? Theme.of(context).colorScheme.surface
            : color,
        backgroundColor: selected ? color : Colors.transparent,
        side: BorderSide(color: color, width: 1.5),
        padding: const EdgeInsets.symmetric(
          horizontal: RaSpace.md,
          vertical: RaSpace.sm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RaRadius.md),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(type.icon, size: 20),
          const SizedBox(width: RaSpace.sm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  type.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                Text(
                  type.hint,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showAddEntrySheet(
  BuildContext context, {
  EntryType initial = EntryType.credit,
  String? customerName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (_) => AddEntrySheet(initial: initial, customerName: customerName),
  );
}

class AddEntrySheet extends StatefulWidget {
  const AddEntrySheet({super.key, required this.initial, this.customerName});
  final EntryType initial;
  final String? customerName;

  @override
  State<AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<AddEntrySheet> {
  late EntryType _type = widget.initial;
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String? _message(ParsedAmount p) => switch (p.error) {
    null => null,
    AmountError.empty => null,
    AmountError.invalidFormat => 'Use digits, like 4500 or 1,250.50',
    AmountError.tooManyDecimals => 'Kobo can only have two digits',
    AmountError.zero => 'Amount must be more than ₦0',
    AmountError.tooLarge =>
      'Largest single entry is ${formatKobo(maxEntryKobo)}',
  };

  @override
  Widget build(BuildContext context) {
    final parsed = parseNairaToKobo(_amount.text);
    final c = LedgerColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        RaSpace.lg,
        0,
        RaSpace.lg,
        MediaQuery.viewInsetsOf(context).bottom + RaSpace.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.customerName ?? 'Choose a customer (Milestone 1)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: RaSpace.lg),
          Row(
            children: [
              for (final t in EntryType.values) ...[
                if (t == EntryType.paid) const SizedBox(width: RaSpace.md),
                Expanded(
                  child: EntryTypeButton(
                    type: t,
                    selected: _type == t,
                    onPressed: () => setState(() => _type = t),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: RaSpace.lg),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              fontFeatures: tabular,
            ),
            decoration: InputDecoration(
              labelText: 'Amount',
              prefixText: '₦ ',
              errorText: _message(parsed),
              helperText: parsed.isValid
                  ? formatKobo(parsed.kobo!, alwaysShowKobo: true)
                  : ' ',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: RaSpace.lg),
          FilledButton(
            onPressed: null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            child: const Text('Saving arrives in Milestone 1'),
          ),
          const SizedBox(height: RaSpace.sm),
          Text(
            'Prototype: nothing on this screen is stored.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.inkMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

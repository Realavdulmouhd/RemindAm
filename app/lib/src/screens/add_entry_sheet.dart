import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../ledger/ledger_repository.dart';
import '../ledger/models.dart';
import '../money/kobo.dart';
import '../providers.dart';
import '../widgets/form_sheet.dart';
import '../widgets/ledger_row.dart';
import 'customer_form_sheet.dart';

extension EntryTypeText on EntryType {
  String get label => switch (this) {
    EntryType.credit => 'Credit',
    EntryType.paid => 'Paid',
    EntryType.reversal => 'Correction',
  };
  String get hint => switch (this) {
    EntryType.credit => 'They owe more',
    EntryType.paid => 'They owe less',
    EntryType.reversal => 'Cancels an entry',
  };
  IconData get icon => switch (this) {
    EntryType.credit => Icons.north_east,
    EntryType.paid => Icons.south_west,
    EntryType.reversal => Icons.undo,
  };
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
    return Semantics(
      selected: selected,
      child: OutlinedButton(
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
      ),
    );
  }
}

Future<void> showAddEntrySheet(
  BuildContext context, {
  EntryType initial = EntryType.credit,
  String? customerId,
}) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (_) => AddEntrySheet(initial: initial, customerId: customerId),
  ).then((saved) {
    if (saved != null) {
      messenger.showSnackBar(
        SnackBar(content: Text(saved), duration: const Duration(seconds: 3)),
      );
    }
  });
}

/// Pops with a confirmation message once the entry is committed locally.
class AddEntrySheet extends ConsumerStatefulWidget {
  const AddEntrySheet({super.key, required this.initial, this.customerId});
  final EntryType initial;
  final String? customerId;

  @override
  ConsumerState<AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends ConsumerState<AddEntrySheet> {
  /// One ID per open form. Saving twice (double tap, retry) reuses it, so
  /// the repository records the entry once.
  final String _entryId = newId();
  late EntryType _type = widget.initial;
  late String? _customerId = widget.customerId;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _search = TextEditingController();
  bool _saving = false;
  bool _submitted = false;
  String? _saveError;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _search.dispose();
    super.dispose();
  }

  String? _message(ParsedAmount p) => switch (p.error) {
    null => null,
    AmountError.empty => _submitted ? 'Enter an amount' : null,
    AmountError.invalidFormat => 'Use digits, like 4500 or 1,250.50',
    AmountError.tooManyDecimals => 'Kobo can only have two digits',
    AmountError.zero => 'Amount must be more than ₦0',
    AmountError.tooLarge =>
      'Largest single entry is ${formatKobo(maxEntryKobo)}',
  };

  Future<void> _save(String customerName) async {
    setState(() => _submitted = true);
    final parsed = parseNairaToKobo(_amount.text);
    final customerId = _customerId;
    if (!parsed.isValid || customerId == null || _saving) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref
          .read(ledgerRepositoryProvider)
          .addEntry(
            id: _entryId,
            customerId: customerId,
            type: _type,
            amountKobo: parsed.kobo!,
            note: _note.text,
          );
      // Only reached after the local transaction committed.
      if (mounted) {
        Navigator.of(context).pop(
          'Saved on this phone: ${_type.label} ${formatKobo(parsed.kobo!)} for $customerName',
        );
      }
    } catch (e) {
      // The form keeps every value so the owner can retry. Retrying reuses
      // the same entry ID, so a save that did commit is not doubled.
      if (mounted) setState(() => _saveError = saveFailureMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = _customerId;
    return id == null ? _picker(context) : _form(context, id);
  }

  Widget _picker(BuildContext context) {
    final customers = ref.watch(customersProvider).value ?? const [];
    final q = _search.text.trim().toLowerCase();
    final shown = customers
        .where((c) => c.name.toLowerCase().contains(q))
        .toList();
    return FormSheetLayout(
      action: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(RaSpace.touch),
        ),
        onPressed: () async {
          final id = await showCustomerForm(context);
          if (id != null && mounted) setState(() => _customerId = id);
        },
        icon: const Icon(Icons.person_add_alt),
        label: const Text('New customer'),
      ),
      children: [
        Text('Who is it for?', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: RaSpace.md),
        TextField(
          controller: _search,
          autofocus: true,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search customers',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: RaSpace.sm),
        if (shown.isEmpty)
          const Padding(
            padding: EdgeInsets.all(RaSpace.lg),
            child: Text('No customer found.', textAlign: TextAlign.center),
          ),
        for (final c in shown)
          LedgerRow(
            title: Text(c.name),
            subtitle: const SizedBox.shrink(),
            trailing: Text(
              formatKobo(c.balanceKobo),
              style: const TextStyle(fontFeatures: tabular),
            ),
            onTap: () => setState(() => _customerId = c.id),
          ),
      ],
    );
  }

  Widget _form(BuildContext context, String customerId) {
    final customer = ref.watch(customerProvider(customerId)).value;
    final name = customer?.name ?? '';
    final parsed = parseNairaToKobo(_amount.text);
    final c = LedgerColors.of(context);
    return FormSheetLayout(
      action: SaveButton(
        label: 'Save ${_type.label.toLowerCase()}',
        onPressed: _saving ? null : () => _save(name),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(name, style: Theme.of(context).textTheme.titleLarge),
            ),
            if (widget.customerId == null)
              TextButton(
                onPressed: () => setState(() => _customerId = null),
                child: const Text('Change'),
              ),
          ],
        ),
        if (customer != null)
          Text(
            'Balance now ${formatKobo(customer.balanceKobo)}',
            style: TextStyle(color: c.inkMuted),
          ),
        const SizedBox(height: RaSpace.lg),
        Row(
          children: [
            for (final t in const [EntryType.credit, EntryType.paid]) ...[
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
          textInputAction: TextInputAction.next,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            fontFeatures: tabular,
          ),
          decoration: InputDecoration(
            labelText: 'Amount',
            prefixText: '₦ ',
            errorText: _message(parsed),
            errorMaxLines: 3,
            helperText: parsed.isValid
                ? formatKobo(parsed.kobo!, alwaysShowKobo: true)
                : ' ',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: RaSpace.sm),
        TextField(
          controller: _note,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Note (optional)',
            counterText: '',
          ),
          onSubmitted: (_) => _save(name),
        ),
        if (_saveError != null) FormError(_saveError!),
      ],
    );
  }
}

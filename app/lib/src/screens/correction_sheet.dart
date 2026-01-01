import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../format/lagos_time.dart';
import '../ledger/models.dart';
import '../money/kobo.dart';
import '../providers.dart';
import '../widgets/form_sheet.dart';
import 'add_entry_sheet.dart';

Future<void> showCorrectionSheet(BuildContext context, LedgerEntry entry) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (_) => CorrectionSheet(entry: entry),
  ).then((msg) {
    if (msg != null) messenger.showSnackBar(SnackBar(content: Text(msg)));
  });
}

/// Corrects an entry by adding a linked reversal, and optionally a
/// replacement with the right amount. The original stays in the history.
class CorrectionSheet extends ConsumerStatefulWidget {
  const CorrectionSheet({super.key, required this.entry});
  final LedgerEntry entry;

  @override
  ConsumerState<CorrectionSheet> createState() => _CorrectionSheetState();
}

class _CorrectionSheetState extends ConsumerState<CorrectionSheet> {
  bool _replace = true;
  final _amount = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final parsed = parseNairaToKobo(_amount.text);
    if (_replace && !parsed.isValid) {
      setState(() => _error = 'Enter the correct amount');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(ledgerRepositoryProvider)
          .correctEntry(
            originalId: widget.entry.id,
            replacementKobo: _replace ? parsed.kobo : null,
          );
      if (mounted) {
        Navigator.of(context).pop(
          _replace
              ? 'Corrected to ${formatKobo(parsed.kobo!)}. Saved on this phone.'
              : 'Entry cancelled. Saved on this phone.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = saveFailureMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final c = LedgerColors.of(context);
    return FormSheetLayout(
      action: SaveButton(
        label: _replace ? 'Save correction' : 'Cancel this entry',
        onPressed: _saving ? null : _save,
      ),
      children: [
        Text(
          'Correct this entry',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: RaSpace.sm),
        Text(
          '${e.type.label} ${formatKobo(e.amountKobo)} on ${formatLagosDateTime(e.recordedAt)}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: RaSpace.sm),
        Text(
          'The original stays in the history, marked as cancelled. A correction line cancels its effect.',
          style: TextStyle(color: c.inkMuted),
        ),
        const SizedBox(height: RaSpace.md),
        RadioGroup<bool>(
          groupValue: _replace,
          onChanged: (v) => setState(() => _replace = v ?? true),
          child: const Column(
            children: [
              RadioListTile(
                value: true,
                contentPadding: EdgeInsets.zero,
                title: Text('Change the amount'),
              ),
              RadioListTile(
                value: false,
                contentPadding: EdgeInsets.zero,
                title: Text('Cancel it completely'),
              ),
            ],
          ),
        ),
        if (_replace)
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              fontFeatures: tabular,
            ),
            decoration: const InputDecoration(
              labelText: 'Correct amount',
              prefixText: '₦ ',
            ),
          ),
        if (_error != null) FormError(_error!),
      ],
    );
  }
}

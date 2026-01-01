import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../ledger/models.dart';
import '../providers.dart';
import '../widgets/form_sheet.dart';

/// Creates a customer, or edits one when [existing] is given.
/// Returns the customer's ID after saving, or null if dismissed.
Future<String?> showCustomerForm(
  BuildContext context, {
  CustomerSummary? existing,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (_) => CustomerFormSheet(existing: existing),
  );
}

class CustomerFormSheet extends ConsumerStatefulWidget {
  const CustomerFormSheet({super.key, this.existing});
  final CustomerSummary? existing;

  @override
  ConsumerState<CustomerFormSheet> createState() => _CustomerFormSheetState();
}

class _CustomerFormSheetState extends ConsumerState<CustomerFormSheet> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(ledgerRepositoryProvider);
    try {
      final existing = widget.existing;
      final String id;
      if (existing == null) {
        id = await repo.createCustomer(name: _name.text, phone: _phone.text);
      } else {
        await repo.updateCustomer(
          existing.id,
          name: _name.text,
          phone: _phone.text,
        );
        id = existing.id;
      }
      if (mounted) Navigator.of(context).pop(id);
    } catch (e) {
      if (mounted) setState(() => _error = saveFailureMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return FormSheetLayout(
      action: SaveButton(
        label: editing ? 'Save changes' : 'Add customer',
        onPressed: _saving ? null : _save,
      ),
      children: [
        Text(
          editing ? 'Edit customer' : 'New customer',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: RaSpace.lg),
        TextField(
          controller: _name,
          autofocus: !editing,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        const SizedBox(height: RaSpace.lg),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Phone (optional)',
            helperText: 'Needed later for WhatsApp reminders',
            helperMaxLines: 2,
          ),
          onSubmitted: (_) => _save(),
        ),
        if (_error != null) FormError(_error!),
      ],
    );
  }
}

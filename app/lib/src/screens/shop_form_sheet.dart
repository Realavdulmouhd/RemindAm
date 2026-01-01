import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../ledger/models.dart';
import '../providers.dart';
import '../widgets/form_sheet.dart';

Future<void> showShopForm(BuildContext context, Shop shop) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => ShopFormSheet(shop: shop),
    );

class ShopFormSheet extends ConsumerStatefulWidget {
  const ShopFormSheet({super.key, required this.shop});
  final Shop shop;

  @override
  ConsumerState<ShopFormSheet> createState() => _ShopFormSheetState();
}

class _ShopFormSheetState extends ConsumerState<ShopFormSheet> {
  late final _name = TextEditingController(text: widget.shop.name);
  late final _phone = TextEditingController(text: widget.shop.phone);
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
    try {
      await ref
          .read(ledgerRepositoryProvider)
          .updateShop(name: _name.text, phone: _phone.text);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = saveFailureMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormSheetLayout(
      action: SaveButton(label: 'Save', onPressed: _saving ? null : _save),
      children: [
        Text('Shop details', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: RaSpace.lg),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Shop name'),
        ),
        const SizedBox(height: RaSpace.lg),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Shop phone (optional)'),
        ),
        if (_error != null) FormError(_error!),
      ],
    );
  }
}

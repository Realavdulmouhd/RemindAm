import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../providers.dart';
import '../widgets/form_sheet.dart';
import '../design/brand_mark.dart';
import 'backup_sheets.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(ledgerRepositoryProvider)
          .createShop(name: _name.text, phone: _phone.text);
    } catch (e) {
      if (mounted) setState(() => _error = saveFailureMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(RaSpace.xl),
          children: [
            const SizedBox(height: RaSpace.lg),
            Row(
              children: [
                const BrandMark(size: 44),
                const SizedBox(width: RaSpace.md),
                Flexible(
                  child: Text(
                    'RemindAm',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: RaSpace.xl),
            Text(
              'Start your credit book',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: RaSpace.sm),
            Text(
              'Record what customers owe and what they pay. It works without internet.',
              style: TextStyle(color: c.inkMuted),
            ),
            const SizedBox(height: RaSpace.xl),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Shop name'),
            ),
            const SizedBox(height: RaSpace.lg),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Shop phone (optional)',
              ),
              onSubmitted: (_) => _start(),
            ),
            if (_error != null) FormError(_error!),
            const SizedBox(height: RaSpace.xl),
            SaveButton(
              label: 'Start my book',
              onPressed: _saving ? null : _start,
            ),
            const SizedBox(height: RaSpace.lg),
            Container(
              padding: const EdgeInsets.all(RaSpace.lg),
              decoration: BoxDecoration(
                border: Border.all(color: c.rule),
                borderRadius: BorderRadius.circular(RaRadius.md),
              ),
              child: Text(
                'Your book is saved on this phone. Export a copy from Settings to keep it safe if the phone '
                'is lost or the app is deleted.',
                style: TextStyle(color: c.inkMuted),
              ),
            ),
            const SizedBox(height: RaSpace.md),
            TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(RaSpace.touch),
              ),
              onPressed: () => startRestore(context, ref),
              icon: const Icon(Icons.settings_backup_restore),
              label: const Text('I have a RemindAm book file'),
            ),
          ],
        ),
      ),
    );
  }
}

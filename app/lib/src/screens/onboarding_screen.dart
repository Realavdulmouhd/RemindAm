import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../providers.dart';
import '../widgets/form_sheet.dart';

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
            const SizedBox(height: RaSpace.xl),
            Text(
              'RemindAm',
              style: TextStyle(color: c.inkMuted, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: RaSpace.sm),
            Text(
              'Start your credit book',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: RaSpace.xl),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Shop name',
                errorText: _error,
              ),
            ),
            const SizedBox(height: RaSpace.lg),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Shop phone (optional)',
              ),
            ),
            const SizedBox(height: RaSpace.xl),
            Container(
              padding: const EdgeInsets.all(RaSpace.lg),
              decoration: BoxDecoration(
                border: Border.all(color: c.rule),
                borderRadius: BorderRadius.circular(RaRadius.md),
              ),
              child: Text(
                'Your book is saved on this phone only. Cloud backup is not available yet, '
                'so if this phone is lost or the app is deleted, the records are lost too.',
                style: TextStyle(color: c.inkMuted),
              ),
            ),
            const SizedBox(height: RaSpace.xl),
            FilledButton(
              onPressed: _saving ? null : _start,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              child: const Text('Start my book'),
            ),
          ],
        ),
      ),
    );
  }
}

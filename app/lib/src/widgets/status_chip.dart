import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';

/// Honest storage status. Cloud sync does not exist yet, so every record
/// lives only on this phone and the chip says exactly that.
class LocalStatusChip extends ConsumerWidget {
  const LocalStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = LedgerColors.of(context);
    return Semantics(
      label: 'Records are saved on this phone only. Not backed up.',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: RaSpace.sm,
          vertical: RaSpace.xs,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: c.rule),
          borderRadius: BorderRadius.circular(RaRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smartphone, size: 14, color: c.inkMuted),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                'This phone only',
                style: TextStyle(fontSize: 12, color: c.inkMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

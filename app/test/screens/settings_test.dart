import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:remindam/src/screens/settings_screen.dart';

import '../support/harness.dart';

void main() {
  testWidgets('Settings uses plain copy and keeps details in Diagnostics', (
    tester,
  ) async {
    final db = await pumpRemindAm(tester, seed: seedSampleBook);
    await tester.tap(find.text('Settings'));
    await settle(tester);

    expect(
      find.text('Saved on this phone. Cloud backup isn’t available yet.'),
      findsOneWidget,
    );
    expect(find.textContaining('will upload'), findsNothing);
    expect(find.textContaining('sync exists'), findsNothing);

    // Implementation details stay folded away until asked for.
    expect(find.text('Navigation'), findsNothing);
    expect(find.text('Changes recorded for future sync'), findsNothing);
    final settingsList = find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Details for support'),
      100,
      scrollable: settingsList,
    );
    await tester.tap(find.text('Details for support'));
    await settle(tester);
    expect(find.text('Platform'), findsOneWidget);
    expect(find.text('Navigation'), findsOneWidget);
    expect(find.text('Changes recorded for future sync'), findsOneWidget);
    await finish(tester, db);
  });
}

import 'package:material_ui/material_ui.dart';

import 'design/tokens.dart';
import 'shell/app_shell.dart';
import 'shell/nav_bar.dart';

class RemindAmApp extends StatelessWidget {
  const RemindAmApp({super.key, this.forceStyle});
  final NavStyle? forceStyle;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RemindAm',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: AppShell(forceStyle: forceStyle),
    );
  }
}

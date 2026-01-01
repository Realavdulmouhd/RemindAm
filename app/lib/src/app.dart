import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'design/tokens.dart';
import 'providers.dart';
import 'screens/onboarding_screen.dart';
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
      home: _Root(forceStyle: forceStyle),
    );
  }
}

class _Root extends ConsumerWidget {
  const _Root({this.forceStyle});
  final NavStyle? forceStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(shopProvider);
    return switch (shop) {
      AsyncData(value: null) => const OnboardingScreen(),
      AsyncData() => AppShell(forceStyle: forceStyle),
      AsyncError(:final error) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(RaSpace.xl),
            child: Text(
              'RemindAm could not open the book on this phone.\n$error',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

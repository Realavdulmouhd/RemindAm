import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'design/brand_mark.dart';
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
      // The error type helps support; the message is not shown because it
      // can contain file paths.
      AsyncError(:final error) => _CentredState(
        title: 'RemindAm could not open the book on this phone',
        detail:
            'Close the app fully and open it again. If this keeps happening, contact support '
            'and mention: ${error.runtimeType}.',
      ),
      _ => const _CentredState(loading: true),
    };
  }
}

class _CentredState extends StatelessWidget {
  const _CentredState({this.title, this.detail, this.loading = false});
  final String? title;
  final String? detail;
  final bool loading;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(RaSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(size: 56),
            const SizedBox(height: RaSpace.lg),
            if (loading)
              const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              )
            else ...[
              Text(
                title!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: RaSpace.sm),
              Text(detail!, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    ),
  );
}

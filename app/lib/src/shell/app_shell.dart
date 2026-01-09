import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../platform/accessibility_prefs.dart';
import '../screens/add_entry_sheet.dart';
import '../screens/customers_screen.dart';
import '../screens/home_screen.dart';
import '../screens/settings_screen.dart';
import 'nav_bar.dart';

const _destinations = [
  RaDestination(Icons.menu_book_outlined, Icons.menu_book, 'Home'),
  RaDestination(Icons.people_outline, Icons.people, 'Customers'),
  RaDestination(Icons.settings_outlined, Icons.settings, 'Settings'),
];

/// Three tabs, each with its own navigator so a tab keeps its stack and
/// scroll position. Add Entry is a separate action, not a tab.
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.forceStyle});

  /// Lets tests pin a style instead of reading the platform.
  final NavStyle? forceStyle;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _navigators = List.generate(3, (_) => GlobalKey<NavigatorState>());
  int _index = 0;
  bool _reduceTransparency = false;

  @override
  void initState() {
    super.initState();
    AccessibilityPrefs.reduceTransparency().then((v) {
      if (mounted) setState(() => _reduceTransparency = v);
    });
  }

  NavStyle _style(BuildContext context) {
    if (widget.forceStyle != null) return widget.forceStyle!;
    if (defaultTargetPlatform != TargetPlatform.iOS) return NavStyle.material;
    if (_reduceTransparency || MediaQuery.highContrastOf(context)) {
      return NavStyle.floatingSolid;
    }
    return NavStyle.floatingGlass;
  }

  void _select(int i) {
    if (i == _index) {
      // Tapping the current tab returns it to its first page.
      _navigators[i].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _index = i);
    }
  }

  void _handleBack() {
    final nav = _navigators[_index].currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else if (_index != 0) {
      setState(() => _index = 0);
    } else {
      SystemNavigator.pop();
    }
  }

  void _openAddEntry() => showAddEntrySheet(context);

  @override
  Widget build(BuildContext context) {
    final style = _style(context);
    final floating = style != NavStyle.material;
    final mq = MediaQuery.of(context);

    final tabs = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < 3; i++)
          Navigator(
            key: _navigators[i],
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => switch (i) {
                0 => const HomeScreen(),
                1 => const CustomersScreen(),
                _ => SettingsScreen(navStyle: style),
              },
            ),
          ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        extendBody: floating,
        body: floating
            ? MediaQuery(
                // Content scrolls under the floating bar but can always
                // scroll clear of it.
                data: mq.copyWith(
                  padding: mq.padding.copyWith(
                    bottom: mq.padding.bottom + floatingBarHeight + RaSpace.xl,
                  ),
                ),
                child: tabs,
              )
            : tabs,
        // Android: Record is the primary action on the ledger tabs only.
        // On Settings it would sit over support details with no ledger in
        // view. The iOS add button stays: it is part of the bar, not over
        // the content.
        floatingActionButton: floating || _index == 2
            ? null
            : FloatingActionButton.extended(
                onPressed: _openAddEntry,
                icon: const Icon(Icons.add),
                label: const Text('Record'),
                tooltip: 'Record credit or payment',
              ),
        bottomNavigationBar: floating
            ? SafeArea(
                minimum: const EdgeInsets.only(bottom: RaSpace.sm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: RaSpace.lg),
                  child: Row(
                    children: [
                      Expanded(
                        child: FloatingNavBar(
                          destinations: _destinations,
                          index: _index,
                          onSelected: _select,
                          glass: style == NavStyle.floatingGlass,
                        ),
                      ),
                      const SizedBox(width: RaSpace.md),
                      _AddButton(onPressed: _openAddEntry),
                    ],
                  ),
                ),
              )
            : NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _select,
                destinations: [
                  for (final d in _destinations)
                    NavigationDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: d.label,
                    ),
                ],
              ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Record credit or payment',
      excludeSemantics: true,
      child: Material(
        color: scheme.primary,
        shape: const CircleBorder(),
        elevation: 4,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: floatingBarHeight,
            child: Icon(Icons.add, size: 30, color: scheme.onPrimary),
          ),
        ),
      ),
    );
  }
}

import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';

class RaDestination {
  const RaDestination(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Which bottom navigation treatment to draw. Kept behind this enum so a
/// native Liquid Glass bridge can replace [floatingGlass] later without
/// touching the screens.
enum NavStyle {
  /// iOS: custom blur-and-tint approximation. This is NOT Apple's native
  /// Liquid Glass material, which Flutter stable does not provide yet
  /// (flutter/flutter#170310).
  floatingGlass,

  /// iOS with Reduce Transparency or Increase Contrast: same shape, solid.
  floatingSolid,

  /// Android: Material navigation bar on a solid surface.
  material,
}

extension NavStyleLabel on NavStyle {
  String get description => switch (this) {
    NavStyle.floatingGlass =>
      'Floating bar, custom glass approximation (not Apple Liquid Glass)',
    NavStyle.floatingSolid => 'Floating bar, solid (Reduce Transparency)',
    NavStyle.material => 'Material navigation bar, solid',
  };
}

/// Height the floating bar occupies above the safe area, used to pad content.
const floatingBarHeight = 64.0;

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.destinations,
    required this.index,
    required this.onSelected,
    required this.glass,
  });

  final List<RaDestination> destinations;
  final int index;
  final ValueChanged<int> onSelected;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final duration = RaMotion.of(context, RaMotion.settle);

    final fill = glass
        ? scheme.surfaceContainerLow.withValues(alpha: dark ? 0.62 : 0.70)
        : scheme.surfaceContainerLow;
    final border = (dark ? Colors.white : RaColors.ink).withValues(alpha: 0.12);

    Widget bar = Container(
      height: floatingBarHeight,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(RaRadius.pill),
        border: Border.all(color: border, width: 0.8),
      ),
      padding: const EdgeInsets.all(6),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth / destinations.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: duration,
                curve: RaMotion.curve,
                left: w * index,
                top: 0,
                bottom: 0,
                width: w,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: dark ? 0.24 : 0.14),
                    borderRadius: BorderRadius.circular(RaRadius.pill),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    Expanded(
                      child: _Item(
                        destinations[i],
                        i == index,
                        () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );

    if (glass) {
      bar = ClipRRect(
        borderRadius: BorderRadius.circular(RaRadius.pill),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: bar,
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(RaRadius.pill),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.4 : 0.10),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: bar,
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.d, this.selected, this.onTap);
  final RaDestination d;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : LedgerColors.of(context).inkMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: d.label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(RaRadius.pill),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: RaSpace.touch),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? d.selectedIcon : d.icon, color: color, size: 24),
              const SizedBox(height: 2),
              Text(
                d.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.3),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

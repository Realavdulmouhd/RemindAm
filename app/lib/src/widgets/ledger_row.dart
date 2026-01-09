import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';

/// True when the user's text size is large enough that a name and an
/// amount no longer fit side by side on a narrow phone.
bool useStackedLayout(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 22;

/// A tappable list row: optional icon, title, subtitle, and a trailing
/// value. With large text the trailing value moves under the title so
/// neither is cut off.
class LedgerRow extends StatelessWidget {
  const LedgerRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.leading,
    this.onTap,
  });

  final Widget title;
  final Widget subtitle;
  final Widget trailing;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final muted = LedgerColors.of(context).inkMuted;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        DefaultTextStyle.merge(
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          child: title,
        ),
        DefaultTextStyle.merge(
          style: TextStyle(color: muted, fontSize: 13),
          child: subtitle,
        ),
      ],
    );
    final stacked = useStackedLayout(context);
    final body = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              text,
              const SizedBox(height: RaSpace.xs),
              trailing,
            ],
          )
        : Row(
            children: [
              Expanded(flex: 3, child: text),
              const SizedBox(width: RaSpace.md),
              // Bounded, so a very large amount wraps instead of pushing
              // the name off screen.
              Flexible(
                flex: 2,
                child: Align(alignment: Alignment.centerRight, child: trailing),
              ),
            ],
          );
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: RaSpace.lg,
            vertical: RaSpace.sm,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: RaSpace.md),
              ],
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

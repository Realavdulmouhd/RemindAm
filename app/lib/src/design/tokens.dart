import 'package:material_ui/material_ui.dart';

/// Design tokens for the "ledger paper" direction: warm paper surfaces,
/// navy ink, and two signal colors that always travel with a text label
/// and an icon, so Credit and Paid never depend on color alone.
abstract final class RaColors {
  // Light
  static const paper = Color(0xFFFBF8F1);
  static const paperRaised = Color(0xFFFFFFFF);
  static const ink = Color(0xFF14213D);
  static const inkMuted = Color(0xFF4A5468);
  static const rule = Color(0xFFE3DDD0);
  static const credit = Color(0xFFA63A12); // rust: amount owed goes up
  static const paid = Color(0xFF0B6B40); // green: amount owed goes down
  static const accent = Color(0xFF1F4FD1);

  // Brand mark diagonal. Kept separate from [paid] so the logo colour can
  // change without changing what a payment looks like.
  static const brandGreen = Color(0xFF1E8E5A);
  static const brandGreenOnDark = Color(0xFF4CC38A);

  // Dark
  static const paperDark = Color(0xFF111418);
  static const paperRaisedDark = Color(0xFF1B2027);
  static const inkDark = Color(0xFFEDE8DD);
  static const inkMutedDark = Color(0xFFA9B0BC);
  static const ruleDark = Color(0xFF2C333D);
  static const creditDark = Color(0xFFFF9C73);
  static const paidDark = Color(0xFF6BD9A2);
  static const accentDark = Color(0xFF8FB0FF);
}

abstract final class RaSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Minimum touch target on both platforms.
  static const touch = 48.0;

  /// Space after the last row of a list so the Android Record button
  /// never covers it.
  static const listEnd = 96.0;
}

abstract final class RaRadius {
  static const sm = 8.0;
  static const md = 14.0;
  static const pill = 999.0;
}

abstract final class RaMotion {
  static const quick = Duration(milliseconds: 180);
  static const settle = Duration(milliseconds: 260);
  static const curve = Curves.easeOutCubic;

  /// Zero when the user asked the system to reduce motion.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

/// Figures line up in columns so amounts can be compared at a glance.
const tabular = [FontFeature.tabularFigures()];

/// Semantic colors that the material ColorScheme does not cover.
@immutable
class LedgerColors extends ThemeExtension<LedgerColors> {
  const LedgerColors({
    required this.credit,
    required this.paid,
    required this.rule,
    required this.inkMuted,
  });

  final Color credit;
  final Color paid;
  final Color rule;
  final Color inkMuted;

  static LedgerColors of(BuildContext context) =>
      Theme.of(context).extension<LedgerColors>()!;

  @override
  LedgerColors copyWith({
    Color? credit,
    Color? paid,
    Color? rule,
    Color? inkMuted,
  }) => LedgerColors(
    credit: credit ?? this.credit,
    paid: paid ?? this.paid,
    rule: rule ?? this.rule,
    inkMuted: inkMuted ?? this.inkMuted,
  );

  @override
  LedgerColors lerp(LedgerColors? other, double t) {
    if (other == null) return this;
    return LedgerColors(
      credit: Color.lerp(credit, other.credit, t)!,
      paid: Color.lerp(paid, other.paid, t)!,
      rule: Color.lerp(rule, other.rule, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
    );
  }
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: dark ? RaColors.accentDark : RaColors.accent,
    onPrimary: dark ? RaColors.paperDark : RaColors.paperRaised,
    secondary: dark ? RaColors.paidDark : RaColors.paid,
    onSecondary: dark ? RaColors.paperDark : RaColors.paperRaised,
    error: dark ? RaColors.creditDark : RaColors.credit,
    onError: dark ? RaColors.paperDark : RaColors.paperRaised,
    surface: dark ? RaColors.paperDark : RaColors.paper,
    onSurface: dark ? RaColors.inkDark : RaColors.ink,
    surfaceContainerLow: dark ? RaColors.paperRaisedDark : RaColors.paperRaised,
    outlineVariant: dark ? RaColors.ruleDark : RaColors.rule,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  final rule = dark ? RaColors.ruleDark : RaColors.rule;
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(RaRadius.md),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    // Filled, outlined fields read as places to type in bright light, more
    // clearly than a thin underline.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: border(rule),
      enabledBorder: border(rule),
      focusedBorder: border(scheme.primary, 2),
      errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 2),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: RaSpace.lg,
        vertical: RaSpace.md,
      ),
    ),
    textTheme: base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    ),
    extensions: [
      LedgerColors(
        credit: dark ? RaColors.creditDark : RaColors.credit,
        paid: dark ? RaColors.paidDark : RaColors.paid,
        rule: dark ? RaColors.ruleDark : RaColors.rule,
        inkMuted: dark ? RaColors.inkMutedDark : RaColors.inkMuted,
      ),
    ],
  );
}

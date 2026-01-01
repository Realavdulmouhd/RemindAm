import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../money/kobo.dart';

/// A large amount that keeps the user's text size.
///
/// When the figure is wider than the screen, it wraps after a thousands
/// comma ("₦12,750," / "500") instead of shrinking or being cut off. Screen
/// readers hear the plain amount.
class AmountText extends StatelessWidget {
  const AmountText(
    this.kobo, {
    super.key,
    required this.style,
    this.semanticsPrefix = '',
  });

  final int kobo;
  final TextStyle style;
  final String semanticsPrefix;

  @override
  Widget build(BuildContext context) {
    final plain = formatKobo(kobo);
    return Semantics(
      label: '$semanticsPrefix$plain',
      excludeSemantics: true,
      child: Text(
        wrappableAmount(plain),
        softWrap: true,
        style: style.copyWith(fontFeatures: tabular),
      ),
    );
  }
}

/// Adds a zero-width space after each thousands comma, giving the line
/// breaker a place to wrap that keeps digit groups whole.
String wrappableAmount(String formatted) => formatted.replaceAll(',', ',​');

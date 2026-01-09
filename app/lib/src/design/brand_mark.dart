import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The RemindAm mark: four upright strokes closed by one diagonal.
///
/// Geometry matches design/brand/build_brand.py (96-unit square), so the
/// in-app mark and the launcher icon are the same drawing.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48, this.monochrome = false});

  final double size;

  /// One colour (the current text colour), for small or tinted uses.
  final bool monochrome;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final ink = scheme.onSurface;
    final diagonal = monochrome
        ? ink
        : (dark ? RaColors.brandGreenOnDark : RaColors.brandGreen);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _TallyPainter(ink: ink, diagonal: diagonal),
      ),
    );
  }
}

class _TallyPainter extends CustomPainter {
  _TallyPainter({required this.ink, required this.diagonal});

  final Color ink;
  final Color diagonal;

  static const _stroke = 13.0;
  static const _gap = 8.5;
  static const _top = 20.0;
  static const _bottom = 76.0;
  static const _cut = 3.0;
  static const _from = Offset(7, 76);
  static const _to = Offset(89, 30); // about 29 degrees from horizontal

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 96);

    final bars = Path();
    const left = (96 - (4 * _stroke + 3 * _gap)) / 2;
    for (var i = 0; i < 4; i++) {
      final x = left + i * (_stroke + _gap);
      bars.addRRect(
        RRect.fromLTRBR(
          x,
          _top,
          x + _stroke,
          _bottom,
          const Radius.circular(_stroke / 2),
        ),
      );
    }

    // Remove a band around the diagonal so the cut stays visible in one
    // colour and at small sizes.
    final d = _to - _from;
    final unit = d / d.distance;
    final normal = Offset(-unit.dy, unit.dx);
    const half = _stroke / 2 + _cut;
    final a = _from - unit * half;
    final b = _to + unit * half;
    final band = Path()
      ..moveTo((a + normal * half).dx, (a + normal * half).dy)
      ..lineTo((b + normal * half).dx, (b + normal * half).dy)
      ..lineTo((b - normal * half).dx, (b - normal * half).dy)
      ..lineTo((a - normal * half).dx, (a - normal * half).dy)
      ..close();

    canvas.drawPath(
      Path.combine(PathOperation.difference, bars, band),
      Paint()..color = ink,
    );
    canvas.drawLine(
      _from,
      _to,
      Paint()
        ..color = diagonal
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TallyPainter old) =>
      old.ink != ink || old.diagonal != diagonal;
}

import 'package:flutter/widgets.dart';

import 'models.dart';

// Soru balonunun renkleri ve çizimleri; web widget'ındaki theme/bubbleTab.ts ile aynı değerler.

Color? _hex(Object? value) {
  if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) return null;
  return Color(int.parse(value.substring(1), radix: 16) | 0xFF000000);
}

class BubbleTabColors {
  const BubbleTabColors({
    required this.tabBackground,
    required this.tabForeground,
    required this.accent,
    required this.accentText,
    required this.cardBackground,
    required this.text,
    required this.muted,
    required this.border,
    required this.fieldBackground,
    required this.chipBackground,
    required this.thanksMark,
  });

  /// Panelde seçilen tema ve sekme / logo renkleri.
  factory BubbleTabColors.of(OnayliyorumWidgetData data) {
    final dark = data.theme == 'dark';
    const accent = Color(0xFFD8F583);
    return BubbleTabColors(
      tabBackground: _hex(data.options['buttonColor']) ?? const Color(0xFF111510),
      tabForeground: _hex(data.options['buttonTextColor']) ?? accent,
      accent: accent,
      accentText: const Color(0xFF111510),
      cardBackground: dark ? const Color(0xFF16181A) : const Color(0xFFFFFFFF),
      text: dark ? const Color(0xFFF4F5EF) : const Color(0xFF16181A),
      muted: dark ? const Color(0xFFB4B8AC) : const Color(0xFF5F625C),
      border: dark ? const Color(0xFF34372F) : const Color(0xFFDCDCD4),
      fieldBackground: dark ? const Color(0xFF202320) : const Color(0xFFF6F6F2),
      chipBackground: dark ? const Color(0xFF202320) : const Color(0xFFFFFFFF),
      thanksMark: dark ? accent : const Color(0xFFCFE96A),
    );
  }

  final Color tabBackground;
  final Color tabForeground;
  final Color accent;
  final Color accentText;
  final Color cardBackground;
  final Color text;
  final Color muted;
  final Color border;
  final Color fieldBackground;
  final Color chipBackground;
  final Color thanksMark;
}

/// Onaylıyorum işareti (logodaki yay); SVG'deki yollarla aynı (viewBox 20.4 1.9 26 26).
class OnayliyorumMark extends StatelessWidget {
  const OnayliyorumMark({super.key, required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: CustomPaint(painter: _MarkPainter(color)));
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 26;
    canvas
      ..save()
      ..translate((size.width - 26 * scale) / 2, (size.height - 26 * scale) / 2)
      ..scale(scale)
      ..translate(-20.4, -1.9);
    final arc = Path()
      ..moveTo(40.8571, 16.1818)
      ..cubicTo(40.8571, 19.6193, 38.0705, 22.4059, 34.633, 22.4059)
      ..cubicTo(31.1956, 22.4059, 28.4089, 19.6193, 28.4089, 16.1818)
      ..lineTo(23.4297, 16.1818)
      ..cubicTo(23.4297, 22.3693, 28.4456, 27.3852, 34.633, 27.3852)
      ..cubicTo(40.8204, 27.3852, 45.8363, 22.3693, 45.8363, 16.1818)
      ..cubicTo(45.8363, 9.99441, 40.8204, 4.97852, 34.633, 4.97852)
      ..lineTo(34.633, 9.95777)
      ..cubicTo(38.0705, 9.95777, 40.8571, 12.7444, 40.8571, 16.1818)
      ..close();
    final tick = Path()
      ..moveTo(27.1616, 2.49023)
      ..cubicTo(27.1616, 5.92769, 24.375, 8.7143, 20.9375, 8.7143)
      ..lineTo(20.9375, 13.6936)
      ..cubicTo(27.1249, 13.6936, 32.1408, 8.67766, 32.1408, 2.49023)
      ..lineTo(27.1616, 2.49023)
      ..close();
    canvas
      ..drawPath(arc, Paint()..color = color)
      ..drawPath(tick, Paint()..color = color.withOpacity(color.opacity * 0.5))
      ..restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => oldDelegate.color != color;
}

/// Kapat simgesi (web'deki 24'lük çarpı, 1.8 kalınlık).
class BubbleTabCloseIcon extends StatelessWidget {
  const BubbleTabCloseIcon({super.key, required this.color, this.size = 18});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: CustomPaint(painter: _ClosePainter(color)));
}

class _ClosePainter extends CustomPainter {
  const _ClosePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 24;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8 * unit
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas
      ..drawLine(Offset(6 * unit, 6 * unit), Offset(18 * unit, 18 * unit), paint)
      ..drawLine(Offset(18 * unit, 6 * unit), Offset(6 * unit, 18 * unit), paint);
  }

  @override
  bool shouldRepaint(_ClosePainter oldDelegate) => oldDelegate.color != color;
}

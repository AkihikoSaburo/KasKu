import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Satu potongan donat.
class DonutSegment {
  const DonutSegment({required this.value, required this.color});

  final double value;
  final Color color;
}

/// Donat sederhana (CustomPainter). Segmen digambar searah jarum jam mulai
/// dari atas, dengan celah tipis antar segmen. [center] ditaruh di tengah.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.segments,
    this.size = 104,
    this.thickness = 14,
    this.center,
    this.semanticsLabel,
  });

  final List<DonutSegment> segments;
  final double size;
  final double thickness;
  final Widget? center;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _DonutPainter(
            segments: segments,
            thickness: thickness,
            trackColor: Theme.of(context).colorScheme.outlineVariant,
          ),
          child: Center(child: center),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.segments,
    required this.thickness,
    required this.trackColor,
  });

  final List<DonutSegment> segments;
  final double thickness;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      thickness / 2,
      thickness / 2,
      size.width - thickness,
      size.height - thickness,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.butt;

    final total = segments.fold(0.0, (a, s) => a + s.value);
    if (total <= 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = trackColor);
      return;
    }

    final visible = segments.where((s) => s.value > 0).toList();
    const fullTurn = math.pi * 2;
    // Celah antar segmen (radian); tidak ada celah kalau cuma satu segmen.
    final gap = visible.length > 1 ? 0.04 : 0.0;
    var start = -math.pi / 2;
    for (final s in visible) {
      final sweep = s.value / total * fullTurn;
      final drawn = math.max(sweep - gap, 0.001);
      canvas.drawArc(rect, start + gap / 2, drawn, false, paint..color = s.color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.thickness != thickness ||
      old.trackColor != trackColor ||
      !_sameSegments(old.segments, segments);

  static bool _sameSegments(List<DonutSegment> a, List<DonutSegment> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].value != b[i].value || a[i].color != b[i].color) return false;
    }
    return true;
  }
}

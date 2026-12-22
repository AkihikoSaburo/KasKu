import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Bar tipis untuk kategori yang LEWAT anggaran: bagian dalam batas (merah
/// muda), celah kecil sebagai penanda batas, lalu bagian yang kelebihan
/// (merah). Lebar bagian dalam batas = batas / terpakai.
///
/// Kalau [spent] tidak melebihi [limit], seluruh bar berwarna bagian dalam
/// batas sepanjang rasio pemakaian.
class OvershootBar extends StatelessWidget {
  const OvershootBar({
    super.key,
    required this.limit,
    required this.spent,
    this.height = 4,
    this.gap = 2,
  });

  final double limit;
  final double spent;
  final double height;
  final double gap;

  static const int _resolution = 1000;

  @override
  Widget build(BuildContext context) {
    final colors = KasKuColors.of(context);
    final radius = BorderRadius.circular(height / 2);

    Widget segment(Color color) => DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: radius),
          child: SizedBox(height: height),
        );

    if (spent <= limit || limit <= 0) {
      final ratio = limit <= 0 ? 0.0 : (spent / limit).clamp(0.0, 1.0);
      return Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: ratio,
          child: segment(colors.dangerWithinLimit),
        ),
      );
    }

    final within = (limit / spent * _resolution).round().clamp(1, _resolution - 1);
    return Row(
      children: [
        Expanded(flex: within, child: segment(colors.dangerWithinLimit)),
        SizedBox(width: gap),
        Expanded(flex: _resolution - within, child: segment(colors.danger)),
      ],
    );
  }
}

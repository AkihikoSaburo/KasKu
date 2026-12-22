import 'package:material_ui/material_ui.dart';

import '../models/category.dart';
import '../models/transaction_model.dart';
import '../theme.dart';

/// Warna tetap per kategori (tidak ikut warna dinamis). Sengaja di util,
/// bukan di model, supaya model tetap bebas dari urusan tampilan.
///
/// Mode gelap memakai versi lebih terang agar tetap terbaca di latar gelap.
const Map<String, (Color light, Color dark)> _kCategoryColors = {
  'kos': (Color(0xFF6366F1), Color(0xFF818CF8)),
  'hiburan': (Color(0xFFF43F5E), Color(0xFFFB7185)),
  'makan': (Color(0xFFF59E0B), Color(0xFFFBBF24)),
  'transport': (Color(0xFF10B981), Color(0xFF34D399)),
  'kuliah': (Color(0xFF0EA5E9), Color(0xFF38BDF8)),
  'lainnya': (Color(0xFF94A3B8), Color(0xFF94A3B8)),
};

/// Warna aksen kategori (ikon, bar, segmen donat). Kategori pemasukan
/// memakai warna pemasukan.
Color categoryColor(BuildContext context, Category category) {
  if (category.type == TransactionType.income) {
    return KasKuColors.of(context).income;
  }
  final pair = _kCategoryColors[category.id] ?? _kCategoryColors['lainnya']!;
  return Theme.of(context).brightness == Brightness.dark ? pair.$2 : pair.$1;
}

/// Latar kotak ikon kategori: warna kategori dengan opacity 14%.
Color categoryTint(BuildContext context, Category category) =>
    categoryColor(context, category).withValues(alpha: 0.14);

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

/// Warna untuk kategori buatan pengguna, dipilih lewat [Category.colorIndex].
/// Sengaja berbeda dari warna kategori bawaan supaya donat tetap terbaca.
const List<(Color light, Color dark)> kCustomCategoryColors = [
  (Color(0xFF8B5CF6), Color(0xFFA78BFA)), // ungu
  (Color(0xFFEC4899), Color(0xFFF472B6)), // pink
  (Color(0xFF14B8A6), Color(0xFF2DD4BF)), // toska
  (Color(0xFFF97316), Color(0xFFFB923C)), // oranye
  (Color(0xFF65A30D), Color(0xFFA3E635)), // hijau limau
  (Color(0xFFA16207), Color(0xFFCA8A04)), // cokelat
  (Color(0xFFC026D3), Color(0xFFE879F9)), // magenta
  (Color(0xFF0891B2), Color(0xFF22D3EE)), // sian
];

/// Warna aksen kategori (ikon, bar, segmen donat). Kategori pemasukan
/// memakai warna pemasukan.
Color categoryColor(BuildContext context, Category category) {
  if (category.type == TransactionType.income) {
    return KasKuColors.of(context).income;
  }
  final pair = _kCategoryColors[category.id] ??
      kCustomCategoryColors[category.colorIndex % kCustomCategoryColors.length];
  return Theme.of(context).brightness == Brightness.dark ? pair.$2 : pair.$1;
}

/// Latar kotak ikon kategori: warna kategori dengan opacity 14%.
Color categoryTint(BuildContext context, Category category) =>
    categoryColor(context, category).withValues(alpha: 0.14);

import 'package:material_ui/material_ui.dart';

import '../models/category.dart';

/// Semua ikon yang mungkin dipakai kategori, ditulis sebagai konstanta.
/// Ini penting: membuat `IconData(codePoint)` secara dinamis membuat build
/// release gagal melakukan "icon tree shaking". Jadi kita cari ikonnya dari
/// daftar konstanta ini berdasarkan codePoint.
const List<IconData> _kCategoryIcons = [
  Icons.restaurant,
  Icons.directions_bus,
  Icons.home,
  Icons.school,
  Icons.movie,
  Icons.more_horiz,
  Icons.family_restroom,
  Icons.workspace_premium,
  Icons.payments,
];

IconData categoryIcon(Category category) {
  for (final icon in _kCategoryIcons) {
    if (icon.codePoint == category.iconCodePoint) return icon;
  }
  return Icons.category;
}

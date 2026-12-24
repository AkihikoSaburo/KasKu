import 'package:material_ui/material_ui.dart';

import '../models/category.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';

/// Ikon di dalam kotak berwarna bersudut bulat.
class IconBox extends StatelessWidget {
  const IconBox({
    super.key,
    required this.icon,
    required this.color,
    required this.background,
    this.size = 40,
    this.iconSize = 20,
    this.radius = 12,
  });

  final IconData icon;
  final Color color;
  final Color? background;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, size: iconSize, color: color),
    );
  }
}

/// [IconBox] dengan ikon dan warna milik [category].
class CategoryIconBox extends StatelessWidget {
  const CategoryIconBox({
    super.key,
    required this.category,
    this.size = 40,
    this.iconSize = 20,
    this.radius = 12,
  });

  final Category category;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return IconBox(
      icon: categoryIcon(category),
      color: categoryColor(context, category),
      background: categoryTint(context, category),
      size: size,
      iconSize: iconSize,
      radius: radius,
    );
  }
}

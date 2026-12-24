import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../pages/home_shell.dart';
import '../state/budget_state.dart';
import '../state/category_state.dart';
import '../theme.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import 'overshoot_bar.dart';

/// Satu kartu peringatan untuk SEMUA kategori yang lewat anggaran.
/// Tidak menampilkan apa pun kalau semua aman.
///
/// Lebih dari 3 kategori: tampil 2 teratas + "Lihat N lainnya".
class BudgetAlertCard extends StatelessWidget {
  const BudgetAlertCard({super.key});

  static const int _maxBeforeCollapse = 3;
  static const int _shownWhenCollapsed = 2;

  @override
  Widget build(BuildContext context) {
    final budgets = context.watch<BudgetState>();
    final categories = context.watch<CategoryState>();
    final items = [
      for (final id in budgets.overBudgetCategoryIds)
        _OverItem(
          category: categories.byId(id),
          limit: budgets.budgetFor(id)!.limit,
          spent: budgets.spentFor(id),
        ),
    ]..sort((a, b) => b.excess.compareTo(a.excess));
    if (items.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colors = KasKuColors.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final tabs = HomeTabs.maybeOf(context);
    void openBudgets() => tabs?.goTo(HomeTabs.anggaran);

    final totalExcess = items.fold(0.0, (a, e) => a + e.excess);
    final shown = items.length > _maxBeforeCollapse
        ? items.take(_shownWhenCollapsed).toList()
        : items;
    final hidden = items.length - shown.length;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.dangerBorder),
        boxShadow: [
          BoxShadow(
            color: colors.danger.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.dangerContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.warning_amber_rounded,
                    size: 22, color: colors.danger),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${items.length} anggaran terlampaui',
                      style: text.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Melebihi anggaran ${formatRupiah(totalExcess)} bulan ini',
                      style: text.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (tabs != null)
                IconButton(
                  tooltip: 'Lihat anggaran',
                  onPressed: openBudgets,
                  constraints: BoxConstraints.tight(const Size.square(32)),
                  padding: EdgeInsets.zero,
                  iconSize: 20,
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.surfaceContainerHigh,
                    foregroundColor: scheme.onSurface,
                  ),
                  icon: const Icon(Icons.chevron_right),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: colors.dangerHighlight,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: colors.dangerBorder),
                  _OverRow(item: shown[i]),
                ],
              ],
            ),
          ),
          if (hidden > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: tabs == null ? null : openBudgets,
                child: Text('Lihat $hidden lainnya'),
              ),
            ),
        ],
      ),
    );
  }
}

class _OverItem {
  const _OverItem({
    required this.category,
    required this.limit,
    required this.spent,
  });

  final Category category;
  final double limit;
  final double spent;

  double get excess => spent - limit;
}

class _OverRow extends StatelessWidget {
  const _OverRow({required this.item});

  final _OverItem item;

  /// Kotak ikon 32 + jarak 10: bar dimulai sejajar teks.
  static const double _textIndent = 42;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = KasKuColors.of(context);
    final text = theme.textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: theme.cardTheme.color,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(categoryIcon(item.category),
                    size: 18, color: categoryColor(context, item.category)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.category.name,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${formatRupiah(item.spent)} dari ${formatRupiah(item.limit)}',
                      // 12px (bukan 10 seperti di Penpot): boleh 2 baris
                      // daripada terpotong di layar sempit.
                      maxLines: 2,
                      style: text.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '+${formatRupiah(item.excess)}',
                style: text.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.dangerText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: _textIndent),
            child: OvershootBar(limit: item.limit, spent: item.spent),
          ),
        ],
      ),
    );
  }
}

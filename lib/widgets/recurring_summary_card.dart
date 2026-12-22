import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../pages/recurring_expense_page.dart';
import '../state/recurring_expense_state.dart';
import '../theme.dart';
import '../utils/format.dart';

/// Kartu "Pengeluaran wajib" di Beranda: berapa tagihan yang sudah lunas,
/// sisa tagihan, dan chip tagihan terlambat / segera jatuh tempo.
///
/// Saldo aman (saldo - tagihan belum dibayar) kini tampil di kartu saldo.
class RecurringSummaryCard extends StatelessWidget {
  const RecurringSummaryCard({super.key});

  static void open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RecurringExpensePage()),
    );
  }

  /// Lebih dari ini, segmen diganti bar biasa agar tidak terlalu kecil.
  static const int _maxSegments = 6;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RecurringExpenseState>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final colors = KasKuColors.of(context);

    final active = state.activeExpenses;

    return Card(
      child: InkWell(
        onTap: () => open(context),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: active.isEmpty
              ? Row(
                  children: [
                    Icon(Icons.repeat, color: scheme.primary),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Belum ada. Ketuk untuk menambah tagihan '
                        'rutin seperti kos, listrik, atau WiFi.',
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${state.paidCount} dari ${active.length} lunas',
                                style: text.titleSmall,
                              ),
                              Text(
                                'Sisa tagihan ${formatRupiah(state.totalUnpaid)}',
                                style: text.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (active.length <= _maxSegments)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < active.length; i++) ...[
                                if (i > 0) const SizedBox(width: 4),
                                Container(
                                  width: 20,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: i < state.paidCount
                                        ? colors.income
                                        : scheme.outlineVariant,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ],
                            ],
                          )
                        else
                          SizedBox(
                            width: 72,
                            child: LinearProgressIndicator(
                              value: state.paidCount / active.length,
                              minHeight: 6,
                              color: colors.income,
                              backgroundColor: scheme.outlineVariant,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        const SizedBox(width: 12),
                        // Penanda visual saja; seluruh kartu sudah bisa diketuk.
                        ExcludeSemantics(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerLow,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.chevron_right,
                              size: 20,
                              color: scheme.onSurface.withValues(alpha: 0.72),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (state.overdue.isNotEmpty ||
                        state.dueSoon.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final e in state.overdue)
                            _BillChip(
                              label: '${e.name} terlambat',
                              icon: Icons.schedule,
                              foreground: colors.warningText,
                              iconColor: colors.warningIcon,
                              background: colors.warningContainer,
                            ),
                          for (final e in state.dueSoon)
                            _BillChip(
                              label: '${e.name} segera jatuh tempo',
                              icon: Icons.event,
                              foreground: scheme.onSecondaryContainer,
                              iconColor: scheme.onSecondaryContainer,
                              background: scheme.secondaryContainer,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _BillChip extends StatelessWidget {
  const _BillChip({
    required this.label,
    required this.icon,
    required this.foreground,
    required this.iconColor,
    required this.background,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color iconColor;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../pages/recurring_expense_page.dart';
import '../state/recurring_expense_state.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/format.dart';

/// Kartu ringkasan pengeluaran wajib di Dashboard: berapa yang sudah lunas,
/// sisa tagihan, tagihan terlambat/segera jatuh tempo, dan saldo yang masih
/// aman dipakai setelah semua tagihan dibayar.
class RecurringSummaryCard extends StatelessWidget {
  const RecurringSummaryCard({super.key});

  void _open(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const RecurringExpensePage(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RecurringExpenseState>();
    final balance = context.select<TransactionState, double>((s) => s.balance);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final active = state.activeExpenses;
    final overdue = state.overdue;
    final dueSoon = state.dueSoon;
    final safeToSpend = balance - state.totalUnpaid;

    return Card(
      child: InkWell(
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.event_repeat),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Pengeluaran wajib', style: text.titleMedium),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 8),
              if (active.isEmpty)
                const Text('Belum ada. Ketuk untuk menambah tagihan rutin '
                    'seperti kos, listrik, atau WiFi.')
              else ...[
                Text(
                  '${state.paidCount} dari ${active.length} lunas · '
                  'sisa ${formatRupiah(state.totalUnpaid)}',
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: state.paidCount / active.length,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
                if (overdue.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _AlertLine(
                    icon: Icons.error_outline,
                    color: scheme.error,
                    text: 'Terlambat: ${overdue.map((e) => e.name).join(', ')}',
                  ),
                ],
                if (dueSoon.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _AlertLine(
                    icon: Icons.schedule,
                    color: Colors.orange,
                    text: 'Segera jatuh tempo: '
                        '${dueSoon.map((e) => e.name).join(', ')}',
                  ),
                ],
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text('Saldo aman dipakai',
                          style: text.labelLarge),
                    ),
                    Text(
                      formatRupiah(safeToSpend),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: safeToSpend < 0
                            ? AppTheme.expenseColor
                            : AppTheme.incomeColor,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Saldo bulan ini dikurangi tagihan yang belum dibayar',
                  style: text.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertLine extends StatelessWidget {
  const _AlertLine({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

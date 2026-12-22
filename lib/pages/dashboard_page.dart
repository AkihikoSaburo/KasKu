import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../services/report_service.dart';
import '../state/budget_state.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/budget_warning_banner.dart';
import '../widgets/month_selector.dart';
import '../widgets/recurring_summary_card.dart';
import '../widgets/status_views.dart';
import 'transaction_form_page.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('KasKu')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-dashboard',
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const TransactionFormPage(),
        )),
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: RefreshIndicator(
        onRefresh: () => context.read<TransactionState>().loadMonth(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          children: const [
            MonthSelector(),
            SizedBox(height: 8),
            BudgetWarningBanner(),
            SizedBox(height: 8),
            _BalanceCard(),
            SizedBox(height: 16),
            RecurringSummaryCard(),
            SizedBox(height: 16),
            _ExpenseByCategoryCard(),
            SizedBox(height: 16),
            _ReportCard(),
          ],
        ),
      ),
    );
  }
}

/// Ringkasan saldo. Memakai `Selector` supaya hanya rebuild jika angka
/// ringkasan berubah (record Dart punya kesamaan nilai, cocok untuk Selector).
class _BalanceCard extends StatelessWidget {
  const _BalanceCard();

  @override
  Widget build(BuildContext context) {
    return Selector<TransactionState,
        ({double income, double expense, double balance, bool loading})>(
      selector: (_, s) => (
        income: s.totalIncome,
        expense: s.totalExpense,
        balance: s.balance,
        loading: s.isLoading,
      ),
      builder: (context, data, _) {
        final text = Theme.of(context).textTheme;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Saldo bulan ini', style: text.labelLarge),
                    const Spacer(),
                    if (data.loading)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatRupiah(data.balance),
                    style: text.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: data.balance < 0 ? AppTheme.expenseColor : null,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _AmountTile(
                        label: 'Pemasukan',
                        value: data.income,
                        icon: Icons.arrow_downward,
                        color: AppTheme.incomeColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _AmountTile(
                        label: 'Pengeluaran',
                        value: data.expense,
                        icon: Icons.arrow_upward,
                        color: AppTheme.expenseColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AmountTile extends StatelessWidget {
  const _AmountTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final double value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatRupiah(value),
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Pengeluaran per kategori + batas anggarannya (jika ada).
class _ExpenseByCategoryCard extends StatelessWidget {
  const _ExpenseByCategoryCard();

  @override
  Widget build(BuildContext context) {
    final byCategory = context.watch<TransactionState>().expenseByCategory;
    final total = byCategory.values.fold(0.0, (a, b) => a + b);
    final budgets = context.watch<BudgetState>();
    final entries = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pengeluaran per kategori',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (entries.isEmpty)
              const EmptyView(
                message: 'Belum ada pengeluaran bulan ini.',
                icon: Icons.pie_chart_outline,
              )
            else
              for (final e in entries)
                _CategoryRow(
                  category: Category.byId(e.key),
                  amount: e.value,
                  share: total == 0 ? 0 : e.value / total,
                  isOver: budgets.isOverBudget(e.key),
                ),
          ],
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.amount,
    required this.share,
    required this.isOver,
  });

  final Category category;
  final double amount;
  final double share;
  final bool isOver;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          Row(
            children: [
              Icon(categoryIcon(category), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(category.name, overflow: TextOverflow.ellipsis),
              ),
              if (isOver)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(Icons.warning_amber_rounded,
                      size: 18, color: scheme.error),
                ),
              Text(formatRupiah(amount)),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: share,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: isOver ? scheme.error : null,
          ),
        ],
      ),
    );
  }
}

/// Kirim ringkasan bulanan lewat POST. Menangani 4 kondisi FutureBuilder:
/// - data kosong (belum ada transaksi → tidak ada yang dilaporkan)
/// - loading
/// - error (termasuk timeout) + tombol "Coba lagi"
/// - data (berhasil terkirim)
class _ReportCard extends StatefulWidget {
  const _ReportCard();

  @override
  State<_ReportCard> createState() => _ReportCardState();
}

class _ReportCardState extends State<_ReportCard> {
  // Future disimpan di state lokal supaya FutureBuilder tidak membuat request
  // ulang setiap kali widget di-rebuild.
  Future<ReportResult>? _future;

  void _send() {
    final tx = context.read<TransactionState>();
    final service = context.read<ReportService>();
    final month = formatMonth(tx.selectedMonthDate);
    final body = StringBuffer()
      ..writeln('Pemasukan: ${formatRupiah(tx.totalIncome)}')
      ..writeln('Pengeluaran: ${formatRupiah(tx.totalExpense)}')
      ..writeln('Saldo: ${formatRupiah(tx.balance)}');
    tx.expenseByCategory.forEach((id, value) {
      body.writeln('- ${Category.byId(id).name}: ${formatRupiah(value)}');
    });
    setState(() {
      _future = service.sendMonthlyReport(
        title: 'Laporan KasKu $month',
        body: body.toString(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasData =
        context.select<TransactionState, bool>((s) => s.items.isNotEmpty);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Laporan bulanan',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (!hasData)
              const EmptyView(
                message: 'Belum ada transaksi untuk dilaporkan bulan ini.',
                icon: Icons.description_outlined,
              )
            else
              FutureBuilder<ReportResult>(
                future: _future,
                builder: (context, snapshot) {
                  if (_future == null) {
                    return FilledButton.icon(
                      onPressed: _send,
                      icon: const Icon(Icons.send),
                      label: const Text('Kirim laporan'),
                    );
                  }
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 12),
                        Expanded(child: Text('Mengirim laporan…')),
                      ],
                    );
                  }
                  if (snapshot.hasError) {
                    return ErrorView(
                      message: snapshot.error.toString(),
                      onRetry: _send,
                    );
                  }
                  final result = snapshot.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.check_circle,
                              color: AppTheme.incomeColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                                'Terkirim (id #${result.id}): ${result.title}'),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: _send,
                        child: const Text('Kirim ulang'),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

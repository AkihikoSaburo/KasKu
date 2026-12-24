import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/transaction_model.dart';
import '../state/budget_state.dart';
import '../state/category_state.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/month_filter.dart';
import '../widgets/status_views.dart';
import 'recurring_expense_page.dart';
import 'transaction_detail_page.dart';
import 'transaction_form_page.dart';

/// Daftar transaksi bulan terpilih, dikelompokkan per tanggal.
class TransactionListPage extends StatelessWidget {
  const TransactionListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaksi'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Tooltip(
              message: 'Pengeluaran wajib',
              child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.primary,
                  minimumSize: const Size(0, 40),
                  fixedSize: const Size.fromHeight(40),
                  padding: const EdgeInsetsDirectional.only(start: 12, end: 14),
                  shape: const StadiumBorder(),
                  textStyle: Theme.of(context).textTheme.labelLarge,
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const RecurringExpensePage(),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.repeat, size: 20),
                    const SizedBox(width: 6),
                    // Di layar sempit (< 360) label penuh memotong judul.
                    Text(MediaQuery.sizeOf(context).width < 360
                        ? 'Wajib'
                        : 'Pengeluaran wajib'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-transactions',
        tooltip: 'Tambah transaksi',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const TransactionFormPage()),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: MonthFilter(),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: _TotalsRow(),
          ),
          Expanded(
            // Consumer: hanya bagian daftar yang rebuild saat data berubah.
            child: Consumer<TransactionState>(
              builder: (context, state, _) {
                if (state.isLoading && state.items.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (state.error != null) {
                  return Center(
                    child: ErrorView(
                      message: state.error!,
                      onRetry: () =>
                          context.read<TransactionState>().loadMonth(),
                    ),
                  );
                }
                if (state.items.isEmpty) {
                  return const Center(
                    child: EmptyView(
                      message: 'Belum ada transaksi di bulan ini.\nTekan + untuk menambah.',
                      icon: Icons.receipt_long_outlined,
                    ),
                  );
                }
                final groups = _groupByDay(state.items);
                return RefreshIndicator(
                  onRefresh: () => context.read<TransactionState>().loadMonth(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    children: [
                      for (final g in groups) ...[
                        _DayHeader(day: g.day, items: g.items),
                        for (final t in g.items) ...[
                          TransactionTile(transaction: t),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Mengelompokkan transaksi (sudah urut terbaru dulu) per hari.
List<({DateTime day, List<TransactionModel> items})> _groupByDay(
  List<TransactionModel> items,
) {
  final groups = <({DateTime day, List<TransactionModel> items})>[];
  for (final t in items) {
    final day = DateTime(t.date.year, t.date.month, t.date.day);
    if (groups.isEmpty || groups.last.day != day) {
      groups.add((day: day, items: [t]));
    } else {
      groups.last.items.add(t);
    }
  }
  return groups;
}

/// Dua kartu ringkas Masuk / Keluar di atas daftar.
class _TotalsRow extends StatelessWidget {
  const _TotalsRow();

  @override
  Widget build(BuildContext context) {
    final income = context.select<TransactionState, double>(
      (s) => s.totalIncome,
    );
    final expense = context.select<TransactionState, double>(
      (s) => s.totalExpense,
    );
    final colors = KasKuColors.of(context);
    return Row(
      children: [
        Expanded(
          child: _TotalCard(
            label: 'Masuk',
            value: income,
            icon: Icons.arrow_downward,
            accent: colors.income,
            tint: colors.incomeContainer,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _TotalCard(
            label: 'Keluar',
            value: expense,
            icon: Icons.arrow_upward,
            accent: colors.danger,
            tint: colors.dangerContainer,
          ),
        ),
      ],
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.tint,
  });

  final String label;
  final double value;
  final IconData icon;
  final Color accent;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return Card(
      child: Semantics(
        label: '$label ${formatRupiah(value)}',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: text.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatRupiahCompact(value),
                        style: text.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Jumat, 5 Des" + total bersih hari itu di kanan.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day, required this.items});

  final DateTime day;
  final List<TransactionModel> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: theme.colorScheme.onSurfaceVariant,
    );
    final net = items.fold(
      0.0,
      (a, t) => a + (t.isIncome ? t.amountIdr : -t.amountIdr),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              DateFormat('EEEE, d MMM', 'id_ID').format(day),
              style: style,
            ),
          ),
          Text(
            '${net < 0 ? '−' : '+'}${formatRupiah(net.abs())}',
            style: style,
          ),
        ],
      ),
    );
  }
}

/// Satu transaksi dalam kartu. Geser ke kiri untuk menghapus.
class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.transaction});

  final TransactionModel transaction;

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final category = context.watch<CategoryState>().byId(t.categoryId);
    final overBudget =
        !t.isIncome &&
        context.select<BudgetState, bool>((s) => s.isOverBudget(t.categoryId));

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final colors = KasKuColors.of(context);
    final sign = t.isIncome ? '+' : '−';
    final hasNote = t.note?.isNotEmpty ?? false;
    final muted = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final radius = BorderRadius.circular(20);

    return Dismissible(
      key: ValueKey(t.id),
      direction: DismissDirection.endToStart,
      background: Container(
        decoration: BoxDecoration(color: scheme.error, borderRadius: radius),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(Icons.delete, color: scheme.onError),
      ),
      confirmDismiss: (_) => confirmDeleteTransaction(context),
      onDismissed: (_) async {
        final messenger = ScaffoldMessenger.of(context);
        try {
          await context.read<TransactionState>().delete(t.id);
          messenger.showSnackBar(
            const SnackBar(content: Text('Transaksi dihapus')),
          );
        } catch (e) {
          messenger.showSnackBar(
            SnackBar(content: Text('Gagal menghapus: $e')),
          );
        }
      },
      child: Card(
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              // Passing data OBJECT lewat constructor.
              builder: (_) => TransactionDetailPage(transaction: t),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: categoryTint(context, category),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        categoryIcon(category),
                        size: 22,
                        color: categoryColor(context, category),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.name,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall,
                          ),
                          Text(
                            hasNote ? t.note! : 'Tanpa catatan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: muted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$sign${formatRupiah(t.amountIdr)}',
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: t.isIncome ? colors.incomeText : null,
                          ),
                        ),
                        if (t.currency != 'IDR')
                          Text(formatMoney(t.amount, t.currency), style: muted),
                      ],
                    ),
                  ],
                ),
                // Selebar kartu (sejajar teks), supaya tidak terpotong nominal.
                if (overBudget)
                  Padding(
                    padding: const EdgeInsets.only(left: 56, top: 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: colors.danger,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Lewat anggaran ${category.name}',
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.dangerText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog konfirmasi hapus, dipakai di list dan halaman detail.
Future<bool> confirmDeleteTransaction(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hapus transaksi?'),
      content: const Text('Transaksi yang dihapus tidak bisa dikembalikan.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  return result ?? false;
}

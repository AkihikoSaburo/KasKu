import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/transaction_model.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/month_selector.dart';
import '../widgets/status_views.dart';
import 'recurring_expense_page.dart';
import 'transaction_detail_page.dart';
import 'transaction_form_page.dart';

class TransactionListPage extends StatelessWidget {
  const TransactionListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaksi'),
        actions: [
          IconButton(
            tooltip: 'Pengeluaran wajib',
            icon: const Icon(Icons.event_repeat),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const RecurringExpensePage(),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-transactions',
        tooltip: 'Tambah transaksi',
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const TransactionFormPage(),
        )),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: MonthSelector(),
          ),
          const Divider(height: 1),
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
                      message:
                          'Belum ada transaksi di bulan ini.\nTekan + untuk menambah.',
                      icon: Icons.receipt_long_outlined,
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => context.read<TransactionState>().loadMonth(),
                  child: ListView.separated(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: state.items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) =>
                        TransactionTile(transaction: state.items[i]),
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

/// Satu baris transaksi. Geser ke kiri untuk menghapus.
class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.transaction});

  final TransactionModel transaction;

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final category = Category.byId(t.categoryId);
    final color = t.isIncome ? AppTheme.incomeColor : AppTheme.expenseColor;
    final sign = t.isIncome ? '+' : '−';

    return Dismissible(
      key: ValueKey(t.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Theme.of(context).colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Icon(Icons.delete, color: Theme.of(context).colorScheme.onError),
      ),
      confirmDismiss: (_) => confirmDeleteTransaction(context),
      onDismissed: (_) async {
        final messenger = ScaffoldMessenger.of(context);
        try {
          await context.read<TransactionState>().delete(t.id);
          messenger.showSnackBar(
              const SnackBar(content: Text('Transaksi dihapus')));
        } catch (e) {
          messenger.showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
        }
      },
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(categoryIcon(category), color: color),
        ),
        title: Text(category.name, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [formatShortDate(t.date), if (t.note?.isNotEmpty ?? false) t.note!]
              .join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '$sign${formatRupiah(t.amountIdr)}',
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
            if (t.currency != 'IDR')
              Text(
                formatMoney(t.amount, t.currency),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          // Passing data OBJECT lewat constructor.
          builder: (_) => TransactionDetailPage(transaction: t),
        )),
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

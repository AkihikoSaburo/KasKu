import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/transaction_model.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import 'transaction_form_page.dart';
import 'transaction_list_page.dart' show confirmDeleteTransaction;

/// Detail satu transaksi.
///
/// Syarat "passing data object": halaman ini menerima [TransactionModel]
/// utuh lewat constructor, bukan hanya id.
class TransactionDetailPage extends StatelessWidget {
  const TransactionDetailPage({super.key, required this.transaction});

  final TransactionModel transaction;

  @override
  Widget build(BuildContext context) {
    // Kalau transaksi diedit, ambil versi terbaru dari state; kalau tidak ada
    // (mis. beda bulan), pakai object yang dikirim lewat constructor.
    final t = context.select<TransactionState, TransactionModel?>(
            (s) => s.findById(transaction.id)) ??
        transaction;
    final category = Category.byId(t.categoryId);
    final color = t.isIncome ? AppTheme.incomeColor : AppTheme.expenseColor;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail transaksi'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => TransactionFormPage(initial: t),
            )),
          ),
          IconButton(
            tooltip: 'Hapus',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, t),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: CircleAvatar(
              radius: 32,
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(categoryIcon(category), color: color, size: 32),
            ),
          ),
          const SizedBox(height: 12),
          Center(child: Text(category.name, style: text.titleMedium)),
          const SizedBox(height: 4),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${t.isIncome ? '+' : '−'}${formatRupiah(t.amountIdr)}',
                style: text.headlineMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                _InfoTile(
                  icon: Icons.swap_vert,
                  label: 'Jenis',
                  value: t.isIncome ? 'Pemasukan' : 'Pengeluaran',
                ),
                _InfoTile(
                  icon: Icons.event,
                  label: 'Tanggal',
                  value: formatLongDate(t.date),
                ),
                _InfoTile(
                  icon: Icons.payments_outlined,
                  label: 'Nominal asli',
                  value: formatMoney(t.amount, t.currency),
                ),
                if (t.currency != 'IDR')
                  _InfoTile(
                    icon: Icons.currency_exchange,
                    label: 'Kurs dipakai',
                    value: '1 ${t.currency} = '
                        '${formatRupiah(t.amount == 0 ? 0 : t.amountIdr / t.amount)}',
                  ),
                _InfoTile(
                  icon: Icons.notes,
                  label: 'Catatan',
                  value: (t.note?.isNotEmpty ?? false) ? t.note! : '—',
                ),
                _InfoTile(
                  icon: t.syncStatus == SyncStatus.synced
                      ? Icons.cloud_done
                      : Icons.cloud_upload_outlined,
                  label: 'Status sinkron',
                  value: t.syncStatus == SyncStatus.synced
                      ? 'Tersinkron'
                      : 'Draft (belum dikirim)',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, TransactionModel t) async {
    final ok = await confirmDeleteTransaction(context);
    if (!ok || !context.mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await context.read<TransactionState>().delete(t.id);
    navigator.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Transaksi dihapus')));
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label, style: Theme.of(context).textTheme.labelMedium),
      subtitle: Text(value, style: Theme.of(context).textTheme.bodyLarge),
    );
  }
}

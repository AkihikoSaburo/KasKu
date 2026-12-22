import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/recurring_expense.dart';
import '../models/transaction_model.dart';
import '../state/budget_state.dart';
import '../state/recurring_expense_state.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/month_selector.dart';
import '../widgets/status_views.dart';
import 'recurring_expense_form_page.dart';
import 'transaction_detail_page.dart';

/// Daftar pengeluaran wajib (kos, listrik, WiFi, ...) dan status bayarnya
/// untuk bulan terpilih.
class RecurringExpensePage extends StatelessWidget {
  const RecurringExpensePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RecurringExpenseState>();
    final expenses = state.expenses;

    Widget body;
    if (state.isLoading && expenses.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.error != null) {
      body = Center(
        child: ErrorView(
          message: state.error!,
          onRetry: () {
            final tx = context.read<TransactionState>();
            context
                .read<RecurringExpenseState>()
                .loadMonth(tx.selectedYear, tx.selectedMonth);
          },
        ),
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          const MonthSelector(),
          const SizedBox(height: 8),
          const _SummaryCard(),
          const SizedBox(height: 16),
          if (expenses.isEmpty)
            const EmptyView(
              message: 'Belum ada pengeluaran wajib.\n'
                  'Tambahkan tagihan rutin seperti kos, listrik, atau WiFi.',
              icon: Icons.event_repeat,
            )
          else
            for (final e in expenses) ...[
              _RecurringTile(expense: e),
              const SizedBox(height: 8),
            ],
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Pengeluaran wajib')),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-recurring',
        tooltip: 'Tambah pengeluaran wajib',
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const RecurringExpenseFormPage(),
        )),
        child: const Icon(Icons.add),
      ),
      body: body,
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RecurringExpenseState>();
    final total = state.activeExpenses.length;
    final paid = state.paidCount;
    final text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$paid dari $total tagihan lunas', style: text.titleMedium),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: total == 0 ? 0 : paid / total,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('Sudah dibayar: ${formatRupiah(state.totalPaid)}'),
                Text(
                  'Sisa: ${formatRupiah(state.totalUnpaid)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringTile extends StatelessWidget {
  const _RecurringTile({required this.expense});

  final RecurringExpense expense;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RecurringExpenseState>();
    final e = expense;
    final scheme = Theme.of(context).colorScheme;
    final status = state.statusOf(e);
    final category = Category.byId(e.categoryId);
    final year = state.selectedYear ?? DateTime.now().year;
    final month = state.selectedMonth ?? DateTime.now().month;
    final payment = state.paymentFor(e.id);

    final (String label, Color color) = switch (status) {
      RecurringStatus.paid => ('Lunas', AppTheme.incomeColor),
      RecurringStatus.overdue => ('Terlambat', scheme.error),
      RecurringStatus.dueSoon => ('Segera jatuh tempo', Colors.orange),
      RecurringStatus.upcoming => ('Belum dibayar', scheme.outline),
    };

    final subtitle = [
      'Jatuh tempo ${formatShortDate(e.dueDateIn(year, month))}',
      if (payment != null)
        'dibayar ${formatRupiah(payment.amountIdr)}'
      else
        formatRupiah(e.amount),
    ].join(' · ');

    return Opacity(
      opacity: e.active ? 1 : 0.5,
      child: Card(
        color: e.active && status == RecurringStatus.overdue
            ? scheme.errorContainer
            : null,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => RecurringExpenseFormPage(initial: e),
          )),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Icon(categoryIcon(category), color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.name,
                        style: Theme.of(context).textTheme.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        e.active ? label : 'Nonaktif',
                        style: TextStyle(
                          color: e.active ? color : scheme.outline,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (!e.active)
                  const SizedBox.shrink()
                else if (status == RecurringStatus.paid)
                  IconButton(
                    tooltip: 'Opsi pembayaran',
                    icon: const Icon(Icons.check_circle,
                        color: AppTheme.incomeColor),
                    onPressed: () => _showPaidOptions(context, e, payment),
                  )
                else
                  FilledButton.tonal(
                    onPressed: () => payRecurringExpense(context, e),
                    child: const Text('Bayar'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showPaidOptions(
    BuildContext context,
    RecurringExpense e,
    TransactionModel? payment,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (payment != null)
              ListTile(
                leading: const Icon(Icons.receipt_long),
                title: const Text('Lihat transaksi pembayaran'),
                onTap: () => Navigator.of(ctx).pop('detail'),
              ),
            ListTile(
              leading: const Icon(Icons.undo),
              title: const Text('Batalkan pembayaran'),
              subtitle: const Text('Transaksi pembayarannya ikut dihapus'),
              onTap: () => Navigator.of(ctx).pop('cancel'),
            ),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;
    if (action == 'detail' && payment != null) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TransactionDetailPage(transaction: payment),
      ));
    } else if (action == 'cancel') {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await context.read<RecurringExpenseState>().cancelPayment(e);
        messenger.showSnackBar(
            SnackBar(content: Text('Pembayaran ${e.name} dibatalkan')));
      } catch (err) {
        messenger.showSnackBar(SnackBar(content: Text('Gagal: $err')));
      }
    }
  }
}

/// Alur "Bayar": dialog konfirmasi nominal & tanggal → buat transaksi →
/// SnackBar (merah jika kategori jadi melebihi anggaran).
/// Dipakai di halaman ini dan di kartu Dashboard.
Future<void> payRecurringExpense(
    BuildContext context, RecurringExpense e) async {
  final state = context.read<RecurringExpenseState>();
  final result = await showDialog<({double amount, DateTime date})>(
    context: context,
    builder: (_) => _PayDialog(
      expense: e,
      initialDate: state.defaultPayDate(e),
    ),
  );
  if (result == null || !context.mounted) return;

  final budgets = context.read<BudgetState>();
  final messenger = ScaffoldMessenger.of(context);
  final errorColor = Theme.of(context).colorScheme.error;
  try {
    final t = await state.pay(e, amount: result.amount, date: result.date);
    if (budgets.isOverBudget(t.categoryId)) {
      final name = Category.byId(t.categoryId).name;
      messenger.showSnackBar(SnackBar(
        backgroundColor: errorColor,
        content: Text('${e.name} lunas, tapi pengeluaran $name melebihi '
            'anggaran!'),
      ));
    } else {
      messenger.showSnackBar(SnackBar(
          content: Text('${e.name} lunas: ${formatRupiah(t.amountIdr)}')));
    }
  } catch (err) {
    messenger.showSnackBar(SnackBar(content: Text('Gagal membayar: $err')));
  }
}

class _PayDialog extends StatefulWidget {
  const _PayDialog({required this.expense, required this.initialDate});

  final RecurringExpense expense;
  final DateTime initialDate;

  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.expense.amount.toStringAsFixed(0));
  late DateTime _date = widget.initialDate;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    // Tanggal dibatasi di bulan tagihan supaya pembayaran tercatat di bulan
    // yang benar.
    final first = DateTime(widget.initialDate.year, widget.initialDate.month);
    final last =
        DateTime(widget.initialDate.year, widget.initialDate.month + 1, 0);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context)
        .pop((amount: parseAmount(_ctrl.text)!, date: _date));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Bayar ${widget.expense.name}'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _ctrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nominal dibayar',
                prefixText: 'Rp ',
                helperText: 'Boleh diubah jika tagihan bulan ini berbeda',
              ),
              validator: (v) {
                final value = parseAmount(v ?? '');
                if (value == null || value <= 0) return 'Masukkan angka > 0';
                return null;
              },
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Tanggal bayar',
                  suffixIcon: Icon(Icons.event),
                ),
                child: Text(formatLongDate(_date),
                    overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Bayar')),
      ],
    );
  }
}

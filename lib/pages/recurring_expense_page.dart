import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/recurring_expense.dart';
import '../state/budget_state.dart';
import '../state/category_state.dart';
import '../state/recurring_expense_state.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/month_filter.dart';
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget body;
    if (state.isLoading && expenses.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (state.error != null) {
      body = Center(
        child: ErrorView(
          message: state.error!,
          onRetry: () {
            final tx = context.read<TransactionState>();
            context.read<RecurringExpenseState>().loadMonth(
              tx.selectedYear,
              tx.selectedMonth,
            );
          },
        ),
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          const MonthFilter(),
          const SizedBox(height: 16),
          const _SummaryCard(),
          const SizedBox(height: 16),
          if (expenses.isEmpty)
            const EmptyView(
              message:
                  'Belum ada pengeluaran wajib.\n'
                  'Tambahkan tagihan rutin seperti kos, listrik, atau WiFi.',
              icon: Icons.repeat,
            )
          else
            for (final e in expenses) ...[
              _RecurringTile(expense: e),
              const SizedBox(height: 12),
            ],
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        titleTextStyle: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
        leadingWidth: 64,
        leading: Center(
          child: IconButton(
            tooltip: 'Kembali',
            constraints: BoxConstraints.tight(const Size.square(44)),
            style: IconButton.styleFrom(
              backgroundColor: theme.cardTheme.color,
              side: BorderSide(color: scheme.outlineVariant),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: const Text('Pengeluaran wajib'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-recurring',
        tooltip: 'Tambah pengeluaran wajib',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const RecurringExpenseFormPage(),
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Tambah tagihan'),
      ),
      body: body,
    );
  }
}

/// Kartu ringkasan gelap: "1 dari 3 lunas", segmen per tagihan, lalu
/// sudah dibayar dan sisa.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard();

  // Latar selalu gelap → warna di atasnya versi terang yang tetap.
  static final Color _muted = Colors.white.withValues(alpha: 0.72);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RecurringExpenseState>();
    final month = context.select<TransactionState, DateTime>(
      (s) => s.selectedMonthDate,
    );
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    const accents = KasKuColors.dark;

    final total = state.activeExpenses.length;
    final paid = state.paidCount;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.onPrimaryFixed, scheme.onPrimaryFixedVariant],
        ),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Tagihan ${DateFormat('MMMM', 'id_ID').format(month)}',
            style: text.bodyMedium?.copyWith(color: _muted),
          ),
          Text(
            total == 0 ? 'Belum ada tagihan' : '$paid dari $total lunas',
            style: text.titleLarge?.copyWith(color: Colors.white),
          ),
          if (total > 0) ...[
            const SizedBox(height: 14),
            Semantics(
              label: '$paid dari $total tagihan lunas',
              excludeSemantics: true,
              child: Row(
                children: [
                  for (var i = 0; i < total; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: i < paid
                              ? accents.income
                              : Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _GlassTile(
                  label: 'Sudah dibayar',
                  value: state.totalPaid,
                  color: accents.income,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _GlassTile(
                  label: 'Sisa',
                  value: state.totalUnpaid,
                  color: accents.warningIcon,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GlassTile extends StatelessWidget {
  const _GlassTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: text.bodySmall?.copyWith(color: _SummaryCard._muted),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(value),
              style: text.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _TileAction { edit, detail, cancel }

class _RecurringTile extends StatelessWidget {
  const _RecurringTile({required this.expense});

  final RecurringExpense expense;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RecurringExpenseState>();
    final e = expense;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final colors = KasKuColors.of(context);
    final status = state.statusOf(e);
    final category = context.watch<CategoryState>().byId(e.categoryId);
    final year = state.selectedYear ?? DateTime.now().year;
    final month = state.selectedMonth ?? DateTime.now().month;
    final payment = state.paymentFor(e.id);
    final due = formatShortDate(e.dueDateIn(year, month));
    final overdue = e.active && status == RecurringStatus.overdue;
    final isPaid = status == RecurringStatus.paid;

    // Ikon status + teks jatuh tempo.
    final (IconData icon, Color iconColor, Color iconBg) = !e.active
        ? (
            categoryIcon(category),
            scheme.onSurfaceVariant,
            scheme.surfaceContainerHigh,
          )
        : switch (status) {
            RecurringStatus.paid => (
              Icons.check,
              colors.income,
              colors.incomeContainer,
            ),
            RecurringStatus.overdue || RecurringStatus.dueSoon => (
              Icons.schedule,
              colors.warningIcon,
              colors.warningContainer,
            ),
            RecurringStatus.upcoming => (
              categoryIcon(category),
              categoryColor(context, category),
              categoryTint(context, category),
            ),
          };
    final (String dueText, Color dueColor) = !e.active
        ? ('Nonaktif', scheme.onSurfaceVariant)
        : switch (status) {
            RecurringStatus.overdue => (
              'Terlambat, jatuh tempo $due',
              colors.warningText,
            ),
            RecurringStatus.dueSoon => (
              'Segera, jatuh tempo $due',
              colors.warningText,
            ),
            _ => ('Jatuh tempo $due', scheme.onSurfaceVariant),
          };

    final radius = BorderRadius.circular(20);
    return Opacity(
      opacity: e.active ? 1 : 0.5,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: overdue
              ? BorderSide(color: colors.warningBorder, width: 1.5)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: () => _edit(context, e),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
            // Di kartu sempit (layar < ±340 px), Bayar/Lunas turun ke bawah
            // info supaya nama tagihan tidak terpotong.
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Lebar konten kartu: ±308 di layar 360, ±268 di layar 320.
                final narrow = constraints.maxWidth < 290;
                final Widget? action = !e.active
                    ? null
                    : isPaid
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.incomeContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Lunas',
                          style: text.bodySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colors.incomeText,
                          ),
                        ),
                      )
                    : FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => payRecurringExpense(context, e),
                        child: const Text('Bayar'),
                      );
                return Row(
                  crossAxisAlignment: narrow
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, size: 22, color: iconColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.name,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            formatRupiah(payment?.amountIdr ?? e.amount),
                            style: text.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            dueText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: dueColor,
                              fontWeight: dueColor == scheme.onSurfaceVariant
                                  ? null
                                  : FontWeight.w600,
                            ),
                          ),
                          if (narrow && action != null) ...[
                            const SizedBox(height: 10),
                            if (isPaid)
                              action
                            else
                              SizedBox(width: double.infinity, child: action),
                          ],
                        ],
                      ),
                    ),
                    if (!narrow && action != null) ...[
                      const SizedBox(width: 8),
                      action,
                    ] else
                      const SizedBox(width: 4),
                    PopupMenuButton<_TileAction>(
                      tooltip: 'Opsi ${e.name}',
                      icon: const Icon(Icons.more_vert),
                      onSelected: (a) => _onAction(context, a, e),
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: _TileAction.edit,
                          child: Text('Ubah tagihan'),
                        ),
                        if (payment != null)
                          const PopupMenuItem(
                            value: _TileAction.detail,
                            child: Text('Lihat transaksi pembayaran'),
                          ),
                        if (isPaid)
                          const PopupMenuItem(
                            value: _TileAction.cancel,
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text('Batalkan pembayaran'),
                              subtitle: Text(
                                'Transaksi pembayarannya ikut dihapus',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void _edit(BuildContext context, RecurringExpense e) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecurringExpenseFormPage(initial: e),
      ),
    );
  }

  Future<void> _onAction(
    BuildContext context,
    _TileAction action,
    RecurringExpense e,
  ) async {
    switch (action) {
      case _TileAction.edit:
        _edit(context, e);
      case _TileAction.detail:
        final payment = context.read<RecurringExpenseState>().paymentFor(e.id);
        if (payment == null) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TransactionDetailPage(transaction: payment),
          ),
        );
      case _TileAction.cancel:
        final messenger = ScaffoldMessenger.of(context);
        try {
          await context.read<RecurringExpenseState>().cancelPayment(e);
          messenger.showSnackBar(
            SnackBar(content: Text('Pembayaran ${e.name} dibatalkan')),
          );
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
  BuildContext context,
  RecurringExpense e,
) async {
  final state = context.read<RecurringExpenseState>();
  final result = await showDialog<({double amount, DateTime date})>(
    context: context,
    builder: (_) =>
        _PayDialog(expense: e, initialDate: state.defaultPayDate(e)),
  );
  if (result == null || !context.mounted) return;

  final budgets = context.read<BudgetState>();
  final categories = context.read<CategoryState>();
  final messenger = ScaffoldMessenger.of(context);
  final errorColor = Theme.of(context).colorScheme.error;
  try {
    final t = await state.pay(e, amount: result.amount, date: result.date);
    if (budgets.isOverBudget(t.categoryId)) {
      final name = categories.byId(t.categoryId).name;
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: errorColor,
          content: Text(
            '${e.name} lunas, tapi pengeluaran $name melebihi '
            'anggaran!',
          ),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${e.name} lunas: ${formatRupiah(t.amountIdr)}'),
        ),
      );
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
  late final TextEditingController _ctrl = TextEditingController(
    text: formatAmountInput(widget.expense.amount),
  );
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
    final last = DateTime(
      widget.initialDate.year,
      widget.initialDate.month + 1,
      0,
    );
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
    Navigator.of(context).pop((amount: parseAmount(_ctrl.text)!, date: _date));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      // Bisa digulir saat keyboard muncul di layar kecil, supaya isi dialog
      // tidak terjepit atau overflow.
      scrollable: true,
      title: Text('Bayar ${widget.expense.name}'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _ctrl,
              keyboardType: TextInputType.number,
              inputFormatters: const [AmountInputFormatter()],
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
                child: Text(
                  formatLongDate(_date),
                  overflow: TextOverflow.ellipsis,
                ),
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

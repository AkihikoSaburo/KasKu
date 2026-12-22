import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/transaction_model.dart';
import '../state/budget_state.dart';
import '../state/transaction_state.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/budget_warning_banner.dart';
import '../widgets/status_views.dart';

/// Anggaran per kategori pengeluaran untuk bulan terpilih.
class BudgetPage extends StatelessWidget {
  const BudgetPage({super.key});

  @override
  Widget build(BuildContext context) {
    final month = context.select<TransactionState, DateTime>(
        (s) => s.selectedMonthDate);
    final budgets = context.watch<BudgetState>();
    final categories = Category.ofType(TransactionType.expense);

    return Scaffold(
      appBar: AppBar(title: Text('Anggaran · ${formatMonth(month)}')),
      body: budgets.error != null
          ? Center(
              child: ErrorView(
                message: budgets.error!,
                onRetry: () => context
                    .read<BudgetState>()
                    .loadMonth(month.year, month.month),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const BudgetWarningBanner(),
                const SizedBox(height: 8),
                Text(
                  'Ketuk kategori untuk mengatur batas pengeluaran bulan ini.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                if (budgets.isLoading) const LinearProgressIndicator(),
                for (final c in categories) ...[
                  _BudgetTile(category: c),
                  const SizedBox(height: 8),
                ],
              ],
            ),
    );
  }
}

class _BudgetTile extends StatelessWidget {
  const _BudgetTile({required this.category});

  final Category category;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<BudgetState>();
    final budget = state.budgetFor(category.id);
    final spent = state.spentFor(category.id);
    final over = state.isOverBudget(category.id);
    final ratio = state.usageRatio(category.id);
    final scheme = Theme.of(context).colorScheme;

    return Card(
      color: over ? scheme.errorContainer : null,
      child: InkWell(
        onTap: () => _editBudget(context, budget?.limit),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(categoryIcon(category)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      category.name,
                      style: Theme.of(context).textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (over)
                    Icon(Icons.warning_amber_rounded, color: scheme.error),
                ],
              ),
              const SizedBox(height: 8),
              if (budget == null)
                Text('Terpakai ${formatRupiah(spent)} · belum ada anggaran',
                    style: Theme.of(context).textTheme.bodySmall)
              else ...[
                LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: over
                      ? scheme.error
                      : ratio >= 0.8
                          ? Colors.orange
                          : null,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    Text('${formatRupiah(spent)} / ${formatRupiah(budget.limit)}'),
                    Text(
                      over
                          ? 'Lebih ${formatRupiah(spent - budget.limit)}'
                          : 'Sisa ${formatRupiah(budget.limit - spent)}',
                      style: TextStyle(
                        color: over ? scheme.error : null,
                        fontWeight: FontWeight.w600,
                      ),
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

  Future<void> _editBudget(BuildContext context, double? current) async {
    final result = await showDialog<_BudgetDialogResult>(
      context: context,
      builder: (_) => _BudgetDialog(category: category, current: current),
    );
    if (result == null || !context.mounted) return;
    final state = context.read<BudgetState>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (result.remove) {
        await state.removeLimit(category.id);
      } else {
        await state.setLimit(category.id, result.limit!);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    }
  }
}

class _BudgetDialogResult {
  const _BudgetDialogResult.set(double this.limit) : remove = false;
  const _BudgetDialogResult.remove()
      : limit = null,
        remove = true;

  final double? limit;
  final bool remove;
}

class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.category, this.current});

  final Category category;
  final double? current;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.current?.toStringAsFixed(0) ?? '',
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context)
        .pop(_BudgetDialogResult.set(parseAmount(_ctrl.text)!));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Anggaran ${widget.category.name}'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Batas per bulan',
            prefixText: 'Rp ',
          ),
          validator: (v) {
            final value = parseAmount(v ?? '');
            if (value == null || value <= 0) return 'Masukkan angka > 0';
            return null;
          },
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        if (widget.current != null)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(const _BudgetDialogResult.remove()),
            child: const Text('Hapus'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Simpan')),
      ],
    );
  }
}

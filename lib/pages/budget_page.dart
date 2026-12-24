import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/transaction_model.dart';
import '../state/budget_state.dart';
import '../state/category_state.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/month_filter.dart';
import '../widgets/status_views.dart';

/// Anggaran per kategori pengeluaran untuk bulan terpilih:
/// ringkasan total, lalu bagian "Perlu perhatian" (lewat anggaran),
/// "Sesuai rencana", dan "Belum ada anggaran".
class BudgetPage extends StatelessWidget {
  const BudgetPage({super.key});

  @override
  Widget build(BuildContext context) {
    final month = context.select<TransactionState, DateTime>(
        (s) => s.selectedMonthDate);
    final budgets = context.watch<BudgetState>();

    final over = <Category>[];
    final onTrack = <Category>[];
    final unset = <Category>[];
    // Kategori yang sudah dihapus tetap tampil selama masih punya anggaran di
    // bulan ini, karena ikut dihitung di ringkasan total.
    final categories = context.watch<CategoryState>().ofType(
          TransactionType.expense,
          keep: (id) => budgets.budgetFor(id) != null,
        );
    for (final c in categories) {
      if (budgets.budgetFor(c.id) == null) {
        unset.add(c);
      } else if (budgets.isOverBudget(c.id)) {
        over.add(c);
      } else {
        onTrack.add(c);
      }
    }
    double excess(Category c) =>
        budgets.spentFor(c.id) - budgets.budgetFor(c.id)!.limit;
    over.sort((a, b) => excess(b).compareTo(excess(a)));
    onTrack.sort((a, b) =>
        budgets.usageRatio(b.id).compareTo(budgets.usageRatio(a.id)));
    unset.sort((a, b) =>
        budgets.spentFor(b.id).compareTo(budgets.spentFor(a.id)));

    return Scaffold(
      appBar: AppBar(title: const Text('Anggaran')),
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
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                const MonthFilter(),
                const SizedBox(height: 16),
                if (budgets.isLoading) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                ],
                _SummaryCard(overCount: over.length),
                if (over.isNotEmpty) ...[
                  const _SectionLabel('Perlu perhatian'),
                  for (final c in over) ...[
                    _BudgetCard(category: c),
                    const SizedBox(height: 12),
                  ],
                ],
                if (onTrack.isNotEmpty) ...[
                  const _SectionLabel('Sesuai rencana'),
                  for (final c in onTrack) ...[
                    _BudgetCard(category: c),
                    const SizedBox(height: 12),
                  ],
                ],
                if (unset.isNotEmpty) ...[
                  const _SectionLabel('Belum ada anggaran'),
                  _UnsetCard(categories: unset),
                ],
              ],
            ),
    );
  }
}

/// Total semua batas dan total terpakai pada kategori yang punya anggaran.
/// Helper tampilan saja (sengaja tidak ditaruh di BudgetState).
({double limit, double spent}) _budgetTotals(BudgetState s) {
  var limit = 0.0;
  var spent = 0.0;
  for (final b in s.budgets) {
    limit += b.limit;
    spent += s.spentFor(b.categoryId);
  }
  return (limit: limit, spent: spent);
}

String _percent(double ratio) => '${(ratio * 100).round()}%';

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.overCount});

  final int overCount;

  @override
  Widget build(BuildContext context) {
    final totals = _budgetTotals(context.watch<BudgetState>());
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final colors = KasKuColors.of(context);
    final ratio = totals.limit > 0 ? totals.spent / totals.limit : 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Semantics(
              label: '${_percent(ratio)} anggaran terpakai',
              excludeSemantics: true,
              child: SizedBox.square(
                dimension: 104,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: ratio.clamp(0.0, 1.0),
                      strokeWidth: 12,
                      strokeCap: StrokeCap.round,
                      color: ratio > 1 ? colors.danger : scheme.primary,
                      backgroundColor: scheme.surfaceContainerHigh,
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_percent(ratio), style: text.titleLarge),
                          Text('terpakai',
                              style: text.bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total anggaran',
                      style: text.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(formatRupiah(totals.limit),
                        style: text.titleLarge),
                  ),
                  const SizedBox(height: 8),
                  if (totals.limit == 0)
                    Text('Belum ada batas. Atur di bawah.',
                        style: text.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant))
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _Pill(
                          label: 'Terpakai ${formatRupiah(totals.spent)}',
                          foreground: scheme.onPrimaryContainer,
                          background: scheme.primaryContainer,
                        ),
                        if (overCount > 0)
                          _Pill(
                            label: '$overCount terlampaui',
                            icon: Icons.warning_amber_rounded,
                            foreground: colors.dangerText,
                            background: colors.dangerContainer,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.foreground,
    required this.background,
    this.icon,
  });

  final String label;
  final Color foreground;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu kategori yang punya anggaran. Ketuk untuk mengubah batas.
class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.category});

  final Category category;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<BudgetState>();
    final limit = state.budgetFor(category.id)!.limit;
    final spent = state.spentFor(category.id);
    final over = state.isOverBudget(category.id);
    final ratio = state.usageRatio(category.id);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final colors = KasKuColors.of(context);
    final accent = categoryColor(context, category);
    final muted = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final radius = BorderRadius.circular(20);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: over ? Border.all(color: colors.dangerWithinLimit) : null,
        boxShadow: over
            ? [
                BoxShadow(
                  color: colors.danger.withValues(alpha: 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: radius),
        child: InkWell(
          onTap: () => _editBudget(context, category, limit),
          child: Padding(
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
                        color: over
                            ? colors.dangerContainer
                            : categoryTint(context, category),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(categoryIcon(category),
                          size: 20, color: over ? colors.danger : accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(category.name,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          Text(
                            over
                                ? 'Lewat ${formatRupiah(spent - limit)}'
                                : 'Sisa ${formatRupiah(limit - spent)}',
                            style: text.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: over
                                  ? colors.dangerText
                                  : colors.incomeText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (over)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: colors.danger,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _percent(ratio),
                          style: text.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colors.onDanger,
                          ),
                        ),
                      )
                    else
                      Text(_percent(ratio), style: text.titleSmall),
                  ],
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: over ? colors.danger : accent,
                  backgroundColor: scheme.surfaceContainerHigh,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text('${formatRupiah(spent)} terpakai',
                          overflow: TextOverflow.ellipsis,
                          style: muted?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 8),
                    Text('Batas ${formatRupiah(limit)}', style: muted),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Satu kartu berisi kategori yang belum punya anggaran, dengan tombol Atur.
class _UnsetCard extends StatelessWidget {
  const _UnsetCard({required this.categories});

  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<BudgetState>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: [
            for (var i = 0; i < categories.length; i++) ...[
              if (i > 0) const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: categoryTint(context, categories[i]),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(categoryIcon(categories[i]),
                          size: 18,
                          color: categoryColor(context, categories[i])),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(categories[i].name,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall),
                          Text(
                            'Terpakai ${formatRupiah(state.spentFor(categories[i].id))}',
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          _editBudget(context, categories[i], null),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text('Atur'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _editBudget(
    BuildContext context, Category category, double? current) async {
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
    text: widget.current == null ? '' : formatAmountInput(widget.current!),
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
      // Bisa digulir saat keyboard muncul di layar kecil, supaya isi dialog
      // tidak terjepit atau overflow.
      scrollable: true,
      title: Text('Anggaran ${widget.category.name}'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: const [AmountInputFormatter()],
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

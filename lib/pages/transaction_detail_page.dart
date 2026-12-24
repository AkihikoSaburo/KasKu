import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/transaction_model.dart';
import '../state/budget_state.dart';
import '../state/category_state.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/icon_box.dart';
import '../widgets/page_app_bar.dart';
import 'transaction_form_page.dart';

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
    final t =
        context.select<TransactionState, TransactionModel?>(
          (s) => s.findById(transaction.id),
        ) ??
        transaction;
    final colors = KasKuColors.of(context);
    final hasNote = t.note?.isNotEmpty ?? false;
    final synced = t.syncStatus == SyncStatus.synced;

    return Scaffold(
      appBar: const PageAppBar(title: 'Detail transaksi'),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    foregroundColor: colors.dangerText,
                    side: BorderSide(color: colors.dangerBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed: () => _delete(context, t),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Hapus'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TransactionFormPage(initial: t),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _AmountCard(transaction: t),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.event_outlined,
                    label: 'Tanggal',
                    value: formatLongDate(t.date),
                  ),
                  if (t.currency != 'IDR') ...[
                    const _InfoDivider(),
                    _InfoRow(
                      icon: Icons.payments_outlined,
                      label: 'Nominal asli',
                      value: formatMoney(t.amount, t.currency),
                    ),
                    const _InfoDivider(),
                    _InfoRow(
                      icon: Icons.currency_exchange,
                      label: 'Kurs dipakai',
                      value:
                          '1 ${t.currency} = '
                          '${formatRupiah(t.amount == 0 ? 0 : t.amountIdr / t.amount)}',
                    ),
                  ],
                  const _InfoDivider(),
                  _InfoRow(
                    icon: Icons.notes,
                    label: 'Catatan',
                    value: hasNote ? t.note! : 'Tidak ada catatan',
                    muted: !hasNote,
                  ),
                  const _InfoDivider(),
                  _InfoRow(
                    icon: synced
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_upload_outlined,
                    iconColor: synced ? colors.income : colors.warningIcon,
                    iconBackground: synced
                        ? colors.incomeContainer
                        : colors.warningContainer,
                    label: 'Status sinkron',
                    value: synced ? 'Tersinkron' : 'Draft (belum dikirim)',
                  ),
                ],
              ),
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
    try {
      await context.read<TransactionState>().delete(t.id);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
      return;
    }
    navigator.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Transaksi dihapus')));
  }
}

/// Kartu utama: ikon kategori, nama kategori, nominal, dan jenis transaksi.
class _AmountCard extends StatelessWidget {
  const _AmountCard({required this.transaction});

  final TransactionModel transaction;

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final category = context.watch<CategoryState>().byId(t.categoryId);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final colors = KasKuColors.of(context);
    final overBudget =
        !t.isIncome &&
        context.select<BudgetState, bool>((s) => s.isOverBudget(t.categoryId));

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          children: [
            CategoryIconBox(
              category: category,
              size: 64,
              iconSize: 32,
              radius: 20,
            ),
            const SizedBox(height: 12),
            Text(
              category.name,
              style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${t.isIncome ? '+' : '−'}${formatRupiah(t.amountIdr)}',
                style: text.displaySmall?.copyWith(
                  color: t.isIncome ? colors.incomeText : scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _Pill(
                  icon: t.isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                  label: t.isIncome ? 'Pemasukan' : 'Pengeluaran',
                  foreground: t.isIncome
                      ? colors.incomeText
                      : colors.dangerText,
                  background: t.isIncome
                      ? colors.incomeContainer
                      : colors.dangerContainer,
                ),
                if (overBudget)
                  _Pill(
                    icon: Icons.warning_amber_rounded,
                    label: 'Lewat anggaran',
                    foreground: colors.dangerText,
                    background: colors.dangerContainer,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.foreground,
    required this.background,
  });

  final IconData icon;
  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontWeight: FontWeight.w700, color: foreground),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.iconColor,
    this.iconBackground,
    this.muted = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? iconColor;
  final Color? iconBackground;

  /// Nilai kosong (mis. tanpa catatan) ditampilkan redup.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBox(
            icon: icon,
            color: iconColor ?? scheme.onSurfaceVariant,
            background: iconBackground ?? scheme.surfaceContainerLow,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: text.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: muted ? scheme.onSurfaceVariant : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoDivider extends StatelessWidget {
  const _InfoDivider();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, indent: 68, endIndent: 16);
}

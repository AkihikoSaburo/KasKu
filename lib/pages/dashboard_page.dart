import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../services/report_service.dart';
import '../state/auth_state.dart';
import '../state/budget_state.dart';
import '../state/category_state.dart';
import '../state/recurring_expense_state.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/budget_alert_card.dart';
import '../widgets/donut_chart.dart';
import '../widgets/month_filter.dart';
import '../widgets/recurring_summary_card.dart';
import '../widgets/status_views.dart';
import 'home_shell.dart';
import 'transaction_form_page.dart';

/// Beranda: ringkasan saldo, pengeluaran wajib, peringatan anggaran,
/// pengeluaran per kategori, dan laporan bulanan.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-dashboard',
        tooltip: 'Tambah transaksi',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const TransactionFormPage()),
        ),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => context.read<TransactionState>().loadMonth(),
          // Bukan ListView: semua bagian dibangun sekaligus (isinya sedikit),
          // jadi kartu peringatan di bawah lipatan tetap ada di pohon widget.
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(),
                SizedBox(height: 16),
                MonthFilter(),
                SizedBox(height: 16),
                _BalanceCard(),
                SizedBox(height: 24),
                _BillsHeader(),
                SizedBox(height: 12),
                RecurringSummaryCard(),
                _AlertSlot(),
                SizedBox(height: 24),
                _SectionHeader(
                  title: 'Pengeluaran per kategori',
                  action: 'Detail',
                  tab: HomeTabs.anggaran,
                ),
                SizedBox(height: 12),
                _ExpenseByCategoryCard(),
                SizedBox(height: 16),
                _ReportCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final email = context.select<AuthState, String?>((s) => s.email);
    final initial = (email == null || email.isEmpty)
        ? null
        : email[0].toUpperCase();

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ringkasan keuangan',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Text('KasKu', style: theme.textTheme.headlineSmall),
            ],
          ),
        ),
        Semantics(
          label: email == null ? 'Akun' : 'Akun $email',
          excludeSemantics: true,
          child: CircleAvatar(
            radius: 20,
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            child: initial == null
                ? const Icon(Icons.person_outline, size: 20)
                : Text(
                    initial,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.action,
    this.tab,
    this.onAction,
  });

  final String title;
  final String action;

  /// Tab tujuan di [HomeShell]; atau pakai [onAction].
  final int? tab;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tabs = HomeTabs.maybeOf(context);
    final onPressed =
        onAction ??
        (tab != null && tabs != null ? () => tabs.goTo(tab!) : null);
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (onPressed != null)
          TextButton(onPressed: onPressed, child: Text(action)),
      ],
    );
  }
}

class _BillsHeader extends StatelessWidget {
  const _BillsHeader();

  @override
  Widget build(BuildContext context) => _SectionHeader(
    title: 'Pengeluaran wajib',
    action: 'Kelola',
    onAction: () => RecurringSummaryCard.open(context),
  );
}

/// Kartu peringatan + jaraknya; tanpa jarak kosong kalau kartu tidak tampil.
class _AlertSlot extends StatelessWidget {
  const _AlertSlot();

  @override
  Widget build(BuildContext context) {
    final hasOver = context.select<BudgetState, bool>(
      (s) => s.overBudgetCategoryIds.isNotEmpty,
    );
    if (!hasOver) return const SizedBox.shrink();
    return const Padding(
      padding: EdgeInsets.only(top: 16),
      child: BudgetAlertCard(),
    );
  }
}

/// Kartu saldo (hero). Memakai `Selector` supaya hanya rebuild jika angka
/// ringkasan berubah (record Dart punya kesamaan nilai, cocok untuk Selector).
class _BalanceCard extends StatelessWidget {
  const _BalanceCard();

  // Latar kartu selalu gelap (di mode terang maupun gelap), jadi warna di
  // atasnya memakai versi terang yang tetap.
  static const Color _onDark = Colors.white;
  static final Color _onDarkMuted = Colors.white.withValues(alpha: 0.72);

  @override
  Widget build(BuildContext context) {
    final unpaid = context.select<RecurringExpenseState, double>(
      (s) => s.totalUnpaid,
    );

    return Selector<
      TransactionState,
      ({double income, double expense, double balance, bool loading})
    >(
      selector: (_, s) => (
        income: s.totalIncome,
        expense: s.totalExpense,
        balance: s.balance,
        loading: s.isLoading,
      ),
      builder: (context, data, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final text = theme.textTheme;
        const accents = KasKuColors.dark;

        final usedRatio = data.income > 0
            ? data.expense / data.income
            : (data.expense > 0 ? double.infinity : 0.0);
        // Label pendek agar muat di samping pill "Aman"; pembaca layar tetap
        // mendapat kalimat lengkap lewat [usedSemantics].
        final usedLabel = data.income > 0
            ? '${(usedRatio * 100).round()}% terpakai'
            : 'Belum ada pemasukan';
        final usedSemantics = data.income > 0
            ? '${(usedRatio * 100).round()}% pemasukan terpakai'
            : usedLabel;
        final safe = data.balance - unpaid;

        return ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [scheme.onPrimaryFixed, scheme.onPrimaryFixedVariant],
              ),
            ),
            child: Stack(
              children: [
                // Dua lingkaran blur dekoratif.
                Positioned(
                  top: -60,
                  right: -40,
                  child: _Glow(color: scheme.primary, size: 180),
                ),
                Positioned(
                  bottom: -70,
                  left: -50,
                  child: _Glow(color: scheme.tertiary, size: 160),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Saldo bulan ini',
                            style: text.bodyMedium?.copyWith(
                              color: _onDarkMuted,
                            ),
                          ),
                          const Spacer(),
                          if (data.loading)
                            const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _onDark,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${data.balance < 0 ? '-' : ''}Rp ',
                                style: text.titleLarge?.copyWith(
                                  fontSize: 20,
                                  color: _onDark,
                                ),
                              ),
                              TextSpan(
                                text: _digits(data.balance),
                                style: text.displayMedium?.copyWith(
                                  color: _onDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _GlassTile(
                              label: 'Pemasukan',
                              value: data.income,
                              icon: Icons.arrow_downward,
                              accent: accents.income,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _GlassTile(
                              label: 'Pengeluaran',
                              value: data.expense,
                              icon: Icons.arrow_upward,
                              accent: accents.danger,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              usedLabel,
                              semanticsLabel: usedSemantics,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: _onDarkMuted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _SafePill(
                            label: 'Aman: ${formatRupiah(safe)}',
                            color: safe < 0 ? accents.danger : accents.income,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: usedRatio.isFinite
                            ? usedRatio.clamp(0.0, 1.0)
                            : 1,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3),
                        color: usedRatio > 1
                            ? accents.danger
                            : scheme.primaryFixedDim,
                        backgroundColor: Colors.white.withValues(alpha: 0.15),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 343000 -> "343.000" (tanpa "Rp" dan tanda).
  static String _digits(double value) =>
      formatRupiah(value.abs()).replaceFirst('Rp', '').trim();
}

/// Pill "Aman: Rp…" di hero. Bisa diketuk untuk membuka Pengeluaran wajib.
class _SafePill extends StatelessWidget {
  const _SafePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Saldo dikurangi pengeluaran wajib yang belum dibayar',
      child: Semantics(
        button: true,
        hint: 'Buka Pengeluaran wajib',
        child: Material(
          color: color.withValues(alpha: 0.16),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => RecurringSummaryCard.open(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w700, color: color),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.chevron_right, size: 14, color: color),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: 0.45), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

class _GlassTile extends StatelessWidget {
  const _GlassTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final double value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 14, color: accent),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(value),
              style: text.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pengeluaran per kategori: donat + daftar kategori dengan bar anggaran.
/// Kategori yang lewat anggaran naik ke atas (kelebihan terbesar dulu).
class _ExpenseByCategoryCard extends StatelessWidget {
  const _ExpenseByCategoryCard();

  @override
  Widget build(BuildContext context) {
    final byCategory = context.watch<TransactionState>().expenseByCategory;
    final budgets = context.watch<BudgetState>();
    final categories = context.watch<CategoryState>();
    final total = byCategory.values.fold(0.0, (a, b) => a + b);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    if (byCategory.isEmpty) {
      return const Card(
        child: EmptyView(
          message: 'Belum ada pengeluaran bulan ini.',
          icon: Icons.pie_chart_outline,
        ),
      );
    }

    final rows = [
      for (final e in byCategory.entries)
        _CategoryData(
          category: categories.byId(e.key),
          amount: e.value,
          share: total == 0 ? 0 : e.value / total,
          limit: budgets.budgetFor(e.key)?.limit,
        ),
    ]..sort(_CategoryData.compare);

    // Donat & "Terbanyak" memakai urutan nominal murni.
    final byAmount = [...rows]..sort((a, b) => b.amount.compareTo(a.amount));
    final top = byAmount.first;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                DonutChart(
                  semanticsLabel: '${rows.length} kategori pengeluaran',
                  segments: [
                    for (final r in byAmount)
                      DonutSegment(
                        value: r.amount,
                        color: categoryColor(context, r.category),
                      ),
                  ],
                  center: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${rows.length}', style: text.titleLarge),
                      Text(
                        'kategori',
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total pengeluaran',
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatRupiah(total),
                          style: text.titleLarge,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: categoryColor(context, top.category),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Terbanyak: ${top.category.name} ${_percent(top.share)}',
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            for (final r in rows) _CategoryRow(data: r),
          ],
        ),
      ),
    );
  }
}

String _percent(double share) => '${(share * 100).round()}%';

class _CategoryData {
  const _CategoryData({
    required this.category,
    required this.amount,
    required this.share,
    required this.limit,
  });

  final Category category;
  final double amount;
  final double share;

  /// null = belum ada anggaran.
  final double? limit;

  bool get hasBudget => limit != null && limit! > 0;
  bool get isOver => hasBudget && amount > limit!;
  double get excess => isOver ? amount - limit! : 0;

  /// Lewat anggaran dulu (kelebihan terbesar), lalu sisanya per nominal.
  static int compare(_CategoryData a, _CategoryData b) {
    if (a.isOver != b.isOver) return a.isOver ? -1 : 1;
    if (a.isOver) return b.excess.compareTo(a.excess);
    return b.amount.compareTo(a.amount);
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.data});

  final _CategoryData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final colors = KasKuColors.of(context);
    final accent = categoryColor(context, data.category);
    final muted = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final tabs = HomeTabs.maybeOf(context);

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: data.isOver ? colors.dangerHighlight : null,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: categoryTint(context, data.category),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(categoryIcon(data.category), size: 20, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    // Nama + persen dalam satu teks: di layar sempit yang
                    // terpotong teksnya, nominal di kanan tidak pernah.
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                            text: data.category.name,
                            style: text.titleSmall,
                          ),
                          const WidgetSpan(child: SizedBox(width: 6)),
                          TextSpan(
                            text: _percent(data.share),
                            style: text.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatRupiah(data.amount),
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: data.isOver ? colors.dangerText : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (data.hasBudget) ...[
                  LinearProgressIndicator(
                    value: (data.amount / data.limit!).clamp(0.0, 1.0),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    color: data.isOver ? colors.danger : accent,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Batas ${formatRupiah(data.limit!)}',
                          overflow: TextOverflow.ellipsis,
                          style: muted,
                        ),
                      ),
                      Text(
                        data.isOver
                            ? 'Lewat ${formatRupiah(data.excess)}'
                            : 'Sisa ${formatRupiah(data.limit! - data.amount)}',
                        style: text.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: data.isOver
                              ? colors.dangerText
                              : colors.incomeText,
                        ),
                      ),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(child: Text('Belum ada anggaran', style: muted)),
                      if (tabs != null)
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => tabs.goTo(HomeTabs.anggaran),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Text(
                              'Atur',
                              style: text.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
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
    final categories = context.read<CategoryState>();
    final month = formatMonth(tx.selectedMonthDate);
    final body = StringBuffer()
      ..writeln('Pemasukan: ${formatRupiah(tx.totalIncome)}')
      ..writeln('Pengeluaran: ${formatRupiah(tx.totalExpense)}')
      ..writeln('Saldo: ${formatRupiah(tx.balance)}');
    tx.expenseByCategory.forEach((id, value) {
      body.writeln('- ${categories.byId(id).name}: ${formatRupiah(value)}');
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
    final hasData = context.select<TransactionState, bool>(
      (s) => s.items.isNotEmpty,
    );
    final month = context.select<TransactionState, DateTime>(
      (s) => s.selectedMonthDate,
    );
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final muted = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    Widget layout({required Widget subtitle, Widget? trailing, Widget? below}) {
      return Card(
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
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.send_outlined,
                      size: 20,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Laporan bulanan', style: text.titleSmall),
                        subtitle,
                      ],
                    ),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 8), trailing],
                ],
              ),
              ?below,
            ],
          ),
        ),
      );
    }

    // Kondisi 1: data kosong.
    if (!hasData) {
      return layout(
        subtitle: Text(
          'Belum ada transaksi untuk dilaporkan bulan ini.',
          style: muted,
        ),
      );
    }

    return FutureBuilder<ReportResult>(
      future: _future,
      builder: (context, snapshot) {
        if (_future == null) {
          return layout(
            subtitle: Text(
              'Kirim ringkasan ${DateFormat('MMMM', 'id_ID').format(month)}',
              style: muted,
            ),
            trailing: FilledButton.tonal(
              onPressed: _send,
              child: const Text('Kirim'),
            ),
          );
        }
        // Kondisi 2: loading.
        if (snapshot.connectionState != ConnectionState.done) {
          return layout(
            subtitle: Text('Mengirim laporan…', style: muted),
            trailing: const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        // Kondisi 3: error + "Coba lagi".
        if (snapshot.hasError) {
          return layout(
            subtitle: Text('Gagal mengirim laporan', style: muted),
            below: ErrorView(
              message: snapshot.error.toString(),
              onRetry: _send,
            ),
          );
        }
        // Kondisi 4: data.
        final result = snapshot.data!;
        return layout(
          subtitle: Text(
            'Terkirim (id #${result.id}): ${result.title}',
            style: text.bodySmall?.copyWith(
              color: KasKuColors.of(context).incomeText,
              fontWeight: FontWeight.w600,
            ),
          ),
          trailing: TextButton(
            onPressed: _send,
            child: const Text('Kirim ulang'),
          ),
        );
      },
    );
  }
}

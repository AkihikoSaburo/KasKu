import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/transaction_state.dart';
import '../utils/format.dart';

/// Filter bulan: baris chip yang bisa digeser (`Sep  Okt  Nov  [Des 2026]
/// Jan`) + tombol kalender yang membuka sheet "Pilih bulan".
///
/// Dipakai bersama Beranda, Transaksi, Anggaran, dan Pengeluaran wajib.
/// State bulan ada di [TransactionState]; Budget & Recurring ikut otomatis
/// karena sudah `bindTo(tx)`.
class MonthFilter extends StatefulWidget {
  const MonthFilter({super.key});

  /// Jumlah bulan sebelum/sesudah bulan terpilih yang ditampilkan.
  static const int monthsBefore = 6;
  static const int monthsAfter = 2;

  @override
  State<MonthFilter> createState() => _MonthFilterState();
}

class _MonthFilterState extends State<MonthFilter> {
  final _activeKey = GlobalKey();
  DateTime? _scrolledTo;

  void _scrollToActive(DateTime month) {
    if (_scrolledTo == month) return;
    _scrolledTo = month;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _activeKey.currentContext;
      if (ctx == null || !ctx.mounted) return;
      Scrollable.ensureVisible(ctx, alignment: 0.7);
    });
  }

  Future<void> _select(DateTime month) =>
      context.read<TransactionState>().loadMonth(month.year, month.month);

  Future<void> _openSheet(DateTime current) async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _MonthPickerSheet(initial: current),
    );
    if (picked == null || !mounted) return;
    await _select(picked);
  }

  @override
  Widget build(BuildContext context) {
    // select: hanya rebuild jika bulan berubah, bukan setiap list berubah.
    final selected = context.select<TransactionState, DateTime>(
        (s) => s.selectedMonthDate);
    _scrollToActive(selected);

    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month);
    final months = [
      for (var i = -MonthFilter.monthsBefore; i <= MonthFilter.monthsAfter; i++)
        DateTime(selected.year, selected.month + i),
    ];

    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: months.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final m = months[i];
                final active = m == selected;
                return _MonthChip(
                  key: active ? _activeKey : null,
                  month: m,
                  active: active,
                  future: m.isAfter(thisMonth),
                  onTap: active ? null : () => _select(m),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          _CalendarButton(onPressed: () => _openSheet(selected)),
        ],
      ),
    );
  }
}

class _MonthChip extends StatelessWidget {
  const _MonthChip({
    super.key,
    required this.month,
    required this.active,
    required this.future,
    required this.onTap,
  });

  final DateTime month;
  final bool active;
  final bool future;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Chip aktif menampilkan tahun ("Mei 2026"), lainnya cukup "Apr".
    final label = DateFormat(active ? 'MMM yyyy' : 'MMM', 'id_ID').format(month);
    final shape = StadiumBorder(
      side: active ? BorderSide.none : BorderSide(color: scheme.outlineVariant),
    );

    return Semantics(
      button: true,
      selected: active,
      label: formatMonth(month),
      excludeSemantics: true,
      child: Opacity(
        opacity: future && !active ? 0.5 : 1,
        child: Material(
          color: active ? scheme.inverseSurface : theme.cardTheme.color,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minWidth: 56),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  color: active ? scheme.onInverseSurface : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarButton extends StatelessWidget {
  const _CalendarButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: 40,
      child: IconButton(
        tooltip: 'Pilih bulan',
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          backgroundColor: scheme.secondaryContainer,
          foregroundColor: scheme.primary,
        ),
        icon: const Icon(Icons.calendar_month_outlined, size: 20),
      ),
    );
  }
}

/// Bottom sheet "Pilih bulan": pemilih tahun ‹ 2026 › + grid 3×4 bulan.
class _MonthPickerSheet extends StatefulWidget {
  const _MonthPickerSheet({required this.initial});

  final DateTime initial;

  @override
  State<_MonthPickerSheet> createState() => _MonthPickerSheetState();
}

class _MonthPickerSheetState extends State<_MonthPickerSheet> {
  static const int _minYear = 2020;
  late int _year = widget.initial.year;
  late DateTime _picked = widget.initial;

  int get _maxYear => DateTime.now().year + 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Pilih bulan', style: text.titleLarge)),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Tahun sebelumnya',
                      onPressed: _year > _minYear
                          ? () => setState(() => _year--)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('$_year', style: text.titleSmall),
                    IconButton(
                      tooltip: 'Tahun berikutnya',
                      onPressed: _year < _maxYear
                          ? () => setState(() => _year++)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.8,
            children: [
              for (var m = 1; m <= 12; m++)
                _MonthCell(
                  month: DateTime(_year, m),
                  selected: _picked == DateTime(_year, m),
                  onTap: () => setState(() => _picked = DateTime(_year, m)),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    final now = DateTime.now();
                    Navigator.of(context).pop(DateTime(now.year, now.month));
                  },
                  child: const Text('Bulan ini'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(_picked),
                  child: const Text('Terapkan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({
    required this.month,
    required this.selected,
    required this.onTap,
  });

  final DateTime month;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      selected: selected,
      label: formatMonth(month),
      excludeSemantics: true,
      child: Material(
        color: selected ? scheme.primary : scheme.surfaceContainerLow,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Center(
            child: Text(
              DateFormat('MMM', 'id_ID').format(month),
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

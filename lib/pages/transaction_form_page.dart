import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/exchange_rate.dart';
import '../models/transaction_model.dart';
import '../services/exchange_rate_service.dart';
import '../state/budget_state.dart';
import '../state/category_state.dart';
import '../state/settings_state.dart';
import '../state/transaction_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/category_picker.dart';
import '../widgets/form_fields.dart';
import '../widgets/status_views.dart';

/// Tambah transaksi (jika [initial] null) atau edit transaksi.
///
/// State form (controller, pilihan dropdown, future kurs) adalah state LOKAL
/// halaman ini, jadi boleh memakai setState. Data transaksi yang dipakai
/// bersama tetap lewat [TransactionState].
class TransactionFormPage extends StatefulWidget {
  const TransactionFormPage({super.key, this.initial});

  final TransactionModel? initial;

  bool get isEdit => initial != null;

  @override
  State<TransactionFormPage> createState() => _TransactionFormPageState();
}

class _TransactionFormPageState extends State<TransactionFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;

  late TransactionType _type;
  late String _categoryId;
  late String _currency;
  late DateTime _date;
  bool _saving = false;

  /// Future kurs untuk FutureBuilder. Disimpan di state supaya request tidak
  /// diulang setiap rebuild.
  Future<ExchangeRate>? _rateFuture;

  /// Kurs terakhir yang berhasil diambil (dipakai saat menyimpan).
  ExchangeRate? _rate;

  @override
  void initState() {
    super.initState();
    final t = widget.initial;
    _type = t?.type ?? TransactionType.expense;
    _categoryId = t?.categoryId ?? Category.ofType(_type).first.id;
    // context.read di initState diperbolehkan (bukan di build()).
    _currency = t?.currency ?? context.read<SettingsState>().defaultCurrency;
    _date = t?.date ?? DateTime.now();
    _amountCtrl = TextEditingController(
      text: t == null ? '' : formatAmountInput(t.amount),
    );
    _noteCtrl = TextEditingController(text: t?.note ?? '');
    if (_currency != 'IDR') _rateFuture = _startRateRequest();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<ExchangeRate> _startRateRequest() {
    final service = context.read<ExchangeRateService>();
    return service.fetchRates(_currency).then((rate) {
      _rate = rate;
      return rate;
    });
  }

  /// Dipanggil dari tombol / saat mata uang berubah.
  void _fetchRate() {
    // Pakai blok { }: callback setState tidak boleh mengembalikan Future.
    setState(() {
      _rateFuture = _startRateRequest();
    });
  }

  void _onCurrencyChanged(String? value) {
    if (value == null || value == _currency) return;
    setState(() => _currency = value);
    // Pindah ke mata uang tanpa desimal (IDR/JPY): "12,50" menjadi "12".
    final amount = parseAmount(_amountCtrl.text);
    if (amount != null && !currencyHasDecimals(value)) {
      _amountCtrl.text = formatAmountInput(amount.truncateToDouble());
    }
    if (value == 'IDR') {
      setState(() => _rateFuture = null);
    } else {
      _fetchRate();
    }
  }

  void _onTypeChanged(Set<TransactionType> selection) {
    final type = selection.first;
    setState(() {
      _type = type;
      if (context.read<CategoryState>().byId(_categoryId).type != type) {
        _categoryId = Category.ofType(type).first.id;
      }
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  /// Nilai IDR untuk nominal saat ini, atau null jika kurs belum ada.
  double? _amountIdrFor(double amount) {
    if (_currency == 'IDR') return amount;
    final rate = _rate;
    if (rate != null && rate.base == _currency && rate.supports('IDR')) {
      return rate.convert(amount, _currency, 'IDR');
    }
    // Saat edit dan kurs gagal diambil: pakai kurs lama transaksi ini.
    final old = widget.initial;
    if (old != null && old.currency == _currency && old.amount > 0) {
      return amount * old.amountIdr / old.amount;
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = parseAmount(_amountCtrl.text)!;
    final amountIdr = _amountIdrFor(amount);
    final messenger = ScaffoldMessenger.of(context);
    if (amountIdr == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Kurs belum tersedia. Ambil kurs dulu sebelum menyimpan.',
          ),
        ),
      );
      return;
    }

    final note = _noteCtrl.text.trim();
    final TransactionModel model;
    if (widget.initial == null) {
      model = TransactionModel.create(
        amount: amount,
        currency: _currency,
        amountIdr: amountIdr,
        categoryId: _categoryId,
        type: _type,
        date: _date,
        note: note.isEmpty ? null : note,
      );
    } else {
      model = widget.initial!.copyWith(
        amount: amount,
        currency: _currency,
        amountIdr: amountIdr,
        categoryId: _categoryId,
        type: _type,
        date: _date,
        note: note.isEmpty ? null : note,
        clearNote: note.isEmpty,
      );
    }

    final txState = context.read<TransactionState>();
    final budgetState = context.read<BudgetState>();
    final categories = context.read<CategoryState>();
    final navigator = Navigator.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    setState(() => _saving = true);
    try {
      if (widget.initial == null) {
        await txState.add(model);
      } else {
        await txState.update(model);
      }
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      return;
    }

    // Peringatan anggaran (hanya relevan jika transaksi ada di bulan yang
    // sedang ditampilkan, karena BudgetState mengikuti bulan itu).
    final sameMonth =
        model.date.year == txState.selectedYear &&
        model.date.month == txState.selectedMonth;
    if (model.isExpense &&
        sameMonth &&
        budgetState.isOverBudget(model.categoryId)) {
      final name = categories.byId(model.categoryId).name;
      final spent = budgetState.spentFor(model.categoryId);
      final limit = budgetState.budgetFor(model.categoryId)!.limit;
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: errorColor,
          duration: const Duration(seconds: 5),
          content: Text(
            'Pengeluaran $name melebihi anggaran! '
            '${formatRupiah(spent)} dari ${formatRupiah(limit)}',
          ),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            widget.isEdit ? 'Transaksi diperbarui' : 'Transaksi disimpan',
          ),
        ),
      );
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    // Halaman form berlatar kartu; field & sel kategori berlatar abu lembut.
    final pageColor = theme.cardTheme.color;
    final fieldColor = scheme.surfaceContainerLow;

    return Scaffold(
      backgroundColor: pageColor,
      appBar: AppBar(
        backgroundColor: pageColor,
        centerTitle: true,
        titleTextStyle: text.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
        leadingWidth: 64,
        leading: Center(
          child: IconButton(
            constraints: BoxConstraints.tight(const Size.square(44)),
            tooltip: 'Kembali',
            style: IconButton.styleFrom(
              backgroundColor: fieldColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        title: Text(widget.isEdit ? 'Edit transaksi' : 'Tambah transaksi'),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            onPressed: _saving ? null : _save,
            child: _saving
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Text('Menyimpan…'),
                    ],
                  )
                : Text(widget.isEdit ? 'Simpan perubahan' : 'Simpan transaksi'),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        // Bukan ListView: ListView membuang field yang tergulir jauh, dan
        // field yang dibuang tidak ikut divalidasi saat menyimpan.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TypeToggle(value: _type, onChanged: (t) => _onTypeChanged({t})),
              const SizedBox(height: 24),
              Text(
                'Nominal',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              CenteredAmountField(
                controller: _amountCtrl,
                leading: _CurrencyChip(
                  value: _currency,
                  onChanged: _onCurrencyChanged,
                ),
                allowDecimal: currencyHasDecimals(_currency),
                onChanged: (_) => setState(() {}), // perbarui preview
                validator: (v) {
                  final value = parseAmount(v ?? '');
                  if (value == null) return 'Masukkan nominal';
                  if (value <= 0) return 'Nominal harus > 0';
                  return null;
                },
              ),
              if (_currency != 'IDR') ...[
                const SizedBox(height: 12),
                Center(child: _buildConversion()),
              ],
              const SizedBox(height: 24),
              CategoryPicker(
                type: _type,
                selectedId: _categoryId,
                cellColor: fieldColor,
                onSelected: (id) => setState(() => _categoryId = id),
              ),
              const SizedBox(height: 20),
              FieldLabel('Tanggal'),
              Material(
                color: fieldColor,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_outlined,
                          size: 22,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            formatLongDate(_date),
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FieldLabel('Catatan (opsional)'),
              TextFormField(
                controller: _noteCtrl,
                minLines: 1,
                maxLines: 2,
                maxLength: 120,
                textInputAction: TextInputAction.done,
                style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: 'Mis. makan siang di kantin',
                  prefixIcon: Icon(
                    Icons.edit_outlined,
                    size: 22,
                    color: scheme.onSurfaceVariant,
                  ),
                  fillColor: fieldColor,
                  counterText: '',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pil hasil konversi. FutureBuilder dengan 4 kondisi:
  /// loading, error (+ Coba lagi), data kosong, dan data ada.
  Widget _buildConversion() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final small = theme.textTheme.bodySmall;

    Widget pill(List<Widget> children) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );

    return FutureBuilder<ExchangeRate>(
      future: _rateFuture,
      builder: (context, snapshot) {
        // Belum ada request (seharusnya jarang terjadi).
        if (_rateFuture == null) {
          return TextButton.icon(
            onPressed: _fetchRate,
            icon: const Icon(Icons.currency_exchange),
            label: Text('Ambil kurs $_currency'),
          );
        }
        // 1. Loading
        if (snapshot.connectionState != ConnectionState.done) {
          return pill([
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text('Mengambil kurs $_currency ke IDR…', style: small),
            ),
          ]);
        }
        // 2. Error (termasuk timeout / tanpa internet)
        if (snapshot.hasError) {
          return ErrorView(
            message: snapshot.error.toString(),
            onRetry: _fetchRate,
          );
        }
        final rate = snapshot.data!;
        // 3. Data kosong: server tidak punya kurs IDR
        if (!rate.supports('IDR')) {
          return EmptyView(
            message: 'Kurs $_currency ke IDR tidak tersedia.',
            icon: Icons.money_off,
          );
        }
        // 4. Data ada
        final perUnit = rate.convert(1, rate.base, 'IDR');
        final amount = parseAmount(_amountCtrl.text);
        return Tooltip(
          message: 'Kurs diperbarui ${formatShortDate(rate.updatedAt)}',
          child: pill([
            Icon(Icons.swap_horiz, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: amount == null || amount <= 0
                          ? 'Isi nominal'
                          : '≈ ${formatRupiah(rate.convert(amount, rate.base, 'IDR'))}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(
                      text: ', 1 ${rate.base} = ${formatRupiah(perUnit)}',
                    ),
                  ],
                ),
                style: small,
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// Pengeluaran / Pemasukan: dua segmen dalam satu jalur.
class _TypeToggle extends StatelessWidget {
  const _TypeToggle({required this.value, required this.onChanged});

  final TransactionType value;
  final ValueChanged<TransactionType> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = KasKuColors.of(context);

    Widget segment(
      TransactionType type,
      String label,
      IconData icon,
      Color iconColor,
    ) {
      final selected = value == type;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(type),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 44,
              decoration: BoxDecoration(
                color: selected ? theme.cardTheme.color : null,
                borderRadius: BorderRadius.circular(12),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: selected ? iconColor : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          segment(
            TransactionType.expense,
            'Pengeluaran',
            Icons.arrow_upward,
            colors.danger,
          ),
          segment(
            TransactionType.income,
            'Pemasukan',
            Icons.arrow_downward,
            colors.income,
          ),
        ],
      ),
    );
  }
}

/// Chip mata uang ("USD ▾") yang membuka menu pilihan.
class _CurrencyChip extends StatelessWidget {
  const _CurrencyChip({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return PopupMenuButton<String>(
      tooltip: 'Mata uang',
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final c in kSupportedCurrencies)
          PopupMenuItem(value: c, child: Text(c)),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: scheme.onSecondaryContainer,
              ),
            ),
            Icon(
              Icons.expand_more,
              size: 20,
              color: scheme.onSecondaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/exchange_rate.dart';
import '../models/transaction_model.dart';
import '../services/exchange_rate_service.dart';
import '../state/budget_state.dart';
import '../state/settings_state.dart';
import '../state/transaction_state.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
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
        text: t == null ? '' : _formatInitialAmount(t.amount));
    _noteCtrl = TextEditingController(text: t?.note ?? '');
    if (_currency != 'IDR') _rateFuture = _startRateRequest();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _formatInitialAmount(double amount) {
    if (amount == amount.roundToDouble()) return amount.toStringAsFixed(0);
    return amount.toStringAsFixed(2);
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
      if (Category.byId(_categoryId).type != type) {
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
      messenger.showSnackBar(const SnackBar(
          content: Text('Kurs belum tersedia. Ambil kurs dulu sebelum menyimpan.')));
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
    final sameMonth = model.date.year == txState.selectedYear &&
        model.date.month == txState.selectedMonth;
    if (model.isExpense &&
        sameMonth &&
        budgetState.isOverBudget(model.categoryId)) {
      final name = Category.byId(model.categoryId).name;
      final spent = budgetState.spentFor(model.categoryId);
      final limit = budgetState.budgetFor(model.categoryId)!.limit;
      messenger.showSnackBar(SnackBar(
        backgroundColor: errorColor,
        duration: const Duration(seconds: 5),
        content: Text(
          'Pengeluaran $name melebihi anggaran! '
          '${formatRupiah(spent)} dari ${formatRupiah(limit)}',
        ),
      ));
    } else {
      messenger.showSnackBar(SnackBar(
          content: Text(widget.isEdit
              ? 'Transaksi diperbarui'
              : 'Transaksi disimpan')));
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final categories = Category.ofType(_type);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Edit transaksi' : 'Tambah transaksi'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Pengeluaran'),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Pemasukan'),
                ),
              ],
              showSelectedIcon: false,
              selected: {_type},
              onSelectionChanged: _onTypeChanged,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Nominal'),
                    onChanged: (_) => setState(() {}), // perbarui preview
                    validator: (v) {
                      final value = parseAmount(v ?? '');
                      if (value == null) return 'Masukkan nominal';
                      if (value <= 0) return 'Nominal harus > 0';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: _currency,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Mata uang'),
                    items: [
                      for (final c in kSupportedCurrencies)
                        DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: _onCurrencyChanged,
                  ),
                ),
              ],
            ),
            if (_currency != 'IDR') ...[
              const SizedBox(height: 12),
              _buildConversion(),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              // key berubah saat jenis berubah → dropdown dibuat ulang dengan
              // initialValue kategori baru.
              key: ValueKey(_type),
              initialValue: _categoryId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: [
                for (final c in categories)
                  DropdownMenuItem(
                    value: c.id,
                    child: Row(
                      children: [
                        Icon(categoryIcon(c), size: 20),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(c.name, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _categoryId = v);
              },
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(4),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Tanggal',
                  suffixIcon: Icon(Icons.event),
                ),
                child: Text(formatLongDate(_date),
                    overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _noteCtrl,
              maxLines: 2,
              maxLength: 120,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save),
              label: Text(_saving ? 'Menyimpan…' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  /// Kotak hasil konversi. FutureBuilder dengan 4 kondisi:
  /// loading, error (+ Coba lagi), data kosong, dan data ada.
  Widget _buildConversion() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FutureBuilder<ExchangeRate>(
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
              return Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Mengambil kurs $_currency → IDR…')),
                ],
              );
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
                message: 'Kurs $_currency → IDR tidak tersedia.',
                icon: Icons.money_off,
              );
            }
            // 4. Data ada
            final perUnit = rate.convert(1, rate.base, 'IDR');
            final amount = parseAmount(_amountCtrl.text);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  amount == null || amount <= 0
                      ? 'Isi nominal untuk melihat hasil konversi'
                      : '≈ ${formatRupiah(rate.convert(amount, rate.base, 'IDR'))}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '1 ${rate.base} = ${formatRupiah(perUnit)} · '
                  'update ${formatShortDate(rate.updatedAt)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

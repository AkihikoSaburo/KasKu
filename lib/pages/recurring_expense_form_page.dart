import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/category.dart';
import '../models/recurring_expense.dart';
import '../models/transaction_model.dart';
import '../state/recurring_expense_state.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';

/// Tambah (jika [initial] null) atau edit pengeluaran wajib.
class RecurringExpenseFormPage extends StatefulWidget {
  const RecurringExpenseFormPage({super.key, this.initial});

  final RecurringExpense? initial;

  bool get isEdit => initial != null;

  @override
  State<RecurringExpenseFormPage> createState() =>
      _RecurringExpenseFormPageState();
}

class _RecurringExpenseFormPageState extends State<RecurringExpenseFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  late String _categoryId;
  late int _dueDay;
  late bool _active;
  bool _saving = false;

  /// Dinaikkan saat template dipilih, supaya dropdown (yang memakai
  /// initialValue) dibuat ulang dengan nilai baru.
  int _formVersion = 0;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _amountCtrl =
        TextEditingController(text: e == null ? '' : e.amount.toStringAsFixed(0));
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _categoryId = e?.categoryId ?? 'kos';
    _dueDay = e?.dueDay ?? 1;
    _active = e?.active ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _applyTemplate(({String name, String categoryId, int dueDay}) t) {
    setState(() {
      _nameCtrl.text = t.name;
      _categoryId = t.categoryId;
      _dueDay = t.dueDay;
      _formVersion++;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final note = _noteCtrl.text.trim();
    final expense = RecurringExpense(
      id: widget.initial?.id ?? const Uuid().v4(),
      name: _nameCtrl.text.trim(),
      amount: parseAmount(_amountCtrl.text)!,
      categoryId: _categoryId,
      dueDay: _dueDay,
      note: note.isEmpty ? null : note,
      active: _active,
    );
    final state = context.read<RecurringExpenseState>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await state.upsert(expense);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      return;
    }
    messenger.showSnackBar(SnackBar(
        content: Text(widget.isEdit
            ? '${expense.name} diperbarui'
            : '${expense.name} ditambahkan')));
    navigator.pop();
  }

  Future<void> _delete() async {
    final e = widget.initial!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus ${e.name}?'),
        content: const Text(
            'Riwayat status lunasnya ikut terhapus. Transaksi pembayaran yang '
            'sudah tercatat tetap ada.\n\nKalau hanya berhenti sementara, '
            'matikan saja "Aktif".'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final state = context.read<RecurringExpenseState>();
    final navigator = Navigator.of(context);
    await state.delete(e.id);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final categories = Category.ofType(TransactionType.expense);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit
            ? 'Edit pengeluaran wajib'
            : 'Tambah pengeluaran wajib'),
        actions: [
          if (widget.isEdit)
            IconButton(
              tooltip: 'Hapus',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!widget.isEdit) ...[
              Text('Pilih cepat',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final t in RecurringExpense.templates)
                    ActionChip(
                      label: Text(t.name),
                      onPressed: () => _applyTemplate(t),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _nameCtrl,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nama tagihan',
                hintText: 'mis. Bayar kos',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nominal per bulan',
                prefixText: 'Rp ',
              ),
              validator: (v) {
                final value = parseAmount(v ?? '');
                if (value == null || value <= 0) return 'Masukkan angka > 0';
                return null;
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('cat-$_formVersion'),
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
                                child: Text(c.name,
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _categoryId = v);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('day-$_formVersion'),
                    initialValue: _dueDay,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Jatuh tempo'),
                    items: [
                      for (var d = 1; d <= 28; d++)
                        DropdownMenuItem(value: d, child: Text('Tgl $d')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _dueDay = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Tanggal dibatasi 1–28 supaya ada di setiap bulan.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _noteCtrl,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                hintText: 'mis. transfer ke Ibu kos',
              ),
            ),
            if (widget.isEdit)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aktif'),
                subtitle: const Text(
                    'Matikan jika tagihan ini sedang tidak berlaku'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save),
              label: Text(_saving ? 'Menyimpan…' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}

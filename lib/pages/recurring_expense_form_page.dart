import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/category.dart';
import '../models/recurring_expense.dart';
import '../models/transaction_model.dart';
import '../state/category_state.dart';
import '../state/recurring_expense_state.dart';
import '../theme.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/format.dart';
import '../widgets/category_picker.dart';
import '../widgets/form_fields.dart';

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

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _amountCtrl = TextEditingController(
      text: e == null ? '' : formatAmountInput(e.amount),
    );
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
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          widget.isEdit
              ? '${expense.name} diperbarui'
              : '${expense.name} ditambahkan',
        ),
      ),
    );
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
          'matikan saja "Aktif".',
        ),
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

  Future<void> _pickDueDay() async {
    final day = await showModalBottomSheet<int>(
      context: context,
      builder: (_) => _DueDaySheet(selected: _dueDay),
    );
    if (day != null) setState(() => _dueDay = day);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final colors = KasKuColors.of(context);
    final categories = context.watch<CategoryState>();
    // Pola form: halaman berlatar kartu; field & sel berlatar abu lembut.
    final pageColor = theme.cardTheme.color;
    final fieldColor = scheme.surfaceContainerLow;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );

    OutlineInputBorder noBorder() => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    );
    InputDecoration fieldDecoration(String hint, IconData icon) =>
        InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, size: 22, color: scheme.onSurfaceVariant),
          fillColor: fieldColor,
          counterText: '',
          border: noBorder(),
          enabledBorder: noBorder(),
        );
    final fieldStyle = text.bodyLarge?.copyWith(fontWeight: FontWeight.w600);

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
        title: Text(widget.isEdit ? 'Edit tagihan' : 'Tambah tagihan'),
        // Penyeimbang tombol kembali agar judul benar-benar di tengah.
        actions: const [SizedBox(width: 64)],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            children: [
              if (widget.isEdit) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      foregroundColor: colors.dangerText,
                      side: BorderSide(color: colors.dangerBorder),
                      shape: buttonShape,
                    ),
                    onPressed: _saving ? null : _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Hapus'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: buttonShape,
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
                      : Text(widget.isEdit ? 'Simpan' : 'Simpan tagihan'),
                ),
              ),
            ],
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
              Text(
                'Nominal per bulan',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              CenteredAmountField(
                controller: _amountCtrl,
                leading: Text(
                  'Rp',
                  style: text.titleLarge?.copyWith(fontSize: 20),
                ),
                validator: (v) {
                  final value = parseAmount(v ?? '');
                  if (value == null || value <= 0) return 'Masukkan angka > 0';
                  return null;
                },
              ),
              const SizedBox(height: 24),
              if (!widget.isEdit) ...[
                const FieldLabel('Pilih cepat'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in RecurringExpense.templates)
                      _TemplateChip(
                        label: t.name,
                        category: categories.byId(t.categoryId),
                        selected: _nameCtrl.text == t.name,
                        background: fieldColor,
                        onTap: () => _applyTemplate(t),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
              const FieldLabel('Nama tagihan'),
              TextFormField(
                controller: _nameCtrl,
                textInputAction: TextInputAction.next,
                style: fieldStyle,
                decoration: fieldDecoration(
                  'Mis. Bayar kos',
                  Icons.receipt_long_outlined,
                ),
                onChanged: (_) => setState(() {}), // sorot chip pilih cepat
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
              ),
              const SizedBox(height: 20),
              CategoryPicker(
                type: TransactionType.expense,
                selectedId: _categoryId,
                cellColor: fieldColor,
                onSelected: (id) => setState(() => _categoryId = id),
              ),
              const SizedBox(height: 20),
              const FieldLabel('Jatuh tempo'),
              Material(
                color: fieldColor,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  onTap: _pickDueDay,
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
                            'Tanggal $_dueDay setiap bulan',
                            overflow: TextOverflow.ellipsis,
                            style: fieldStyle,
                          ),
                        ),
                        Icon(Icons.expand_more, color: scheme.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tanggal dibatasi 1–28 supaya ada di setiap bulan.',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              const FieldLabel('Catatan (opsional)'),
              TextFormField(
                controller: _noteCtrl,
                minLines: 1,
                maxLines: 2,
                maxLength: 120,
                textInputAction: TextInputAction.done,
                style: fieldStyle,
                decoration: fieldDecoration(
                  'Mis. transfer ke Ibu kos',
                  Icons.edit_outlined,
                ),
              ),
              if (widget.isEdit) ...[
                const SizedBox(height: 20),
                Material(
                  color: fieldColor,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: Text('Aktif', style: text.titleSmall),
                    subtitle: Text(
                      'Matikan jika tagihan ini sedang tidak berlaku',
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Chip "Pilih cepat": ikon kategori + nama template.
class _TemplateChip extends StatelessWidget {
  const _TemplateChip({
    required this.label,
    required this.category,
    required this.selected,
    required this.background,
    required this.onTap,
  });

  final String label;
  final Category category;
  final bool selected;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = categoryColor(context, category);
    final shape = StadiumBorder(
      side: selected ? BorderSide(color: accent, width: 1.5) : BorderSide.none,
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? categoryTint(context, category) : background,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(categoryIcon(category), size: 18, color: accent),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sheet pilih tanggal jatuh tempo 1–28 (grid 7 kolom).
class _DueDaySheet extends StatelessWidget {
  const _DueDaySheet({required this.selected});

  final int selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Jatuh tempo setiap bulan', style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Tanggal dibatasi 1–28 supaya ada di setiap bulan.',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              children: [
                for (var d = 1; d <= 28; d++)
                  Semantics(
                    button: true,
                    selected: d == selected,
                    label: 'Tanggal $d',
                    excludeSemantics: true,
                    child: Material(
                      color: d == selected
                          ? scheme.primary
                          : scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).pop(d),
                        child: Center(
                          child: Text(
                            '$d',
                            style: text.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: d == selected
                                  ? scheme.onPrimary
                                  : scheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

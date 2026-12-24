import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/transaction_model.dart';
import '../state/category_state.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import 'form_fields.dart';

/// Label "Kategori" + [CategoryGrid], termasuk membuat dan mengubah kategori
/// sendiri. Dipakai form transaksi dan form tagihan.
class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    super.key,
    required this.type,
    required this.selectedId,
    required this.cellColor,
    required this.onSelected,
  });

  final TransactionType type;
  final String selectedId;
  final Color cellColor;
  final ValueChanged<String> onSelected;

  Future<void> _openSheet(BuildContext context, {Category? initial}) async {
    final result = await showModalBottomSheet<Category>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CategorySheet(type: type, initial: initial),
    );
    if (result == null || !context.mounted) return;
    onSelected(result.archived ? Category.ofType(type).first.id : result.id);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<CategoryState>();
    final selected = state.byId(selectedId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Kategori'),
        CategoryGrid(
          // Transaksi lama bisa memakai kategori yang sudah dihapus.
          categories: state.ofType(type, keep: (id) => id == selectedId),
          selectedId: selectedId,
          cellColor: cellColor,
          onSelected: onSelected,
          onCreate: () => _openSheet(context),
        ),
        if (state.isCustom(selectedId) && !selected.archived)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => _openSheet(context, initial: selected),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(
                'Ubah ${selected.name}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    );
  }
}

/// Bottom sheet buat/ubah kategori: nama + pilihan ikon. Mengembalikan
/// kategori yang disimpan (`archived` = baru saja dihapus).
class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.type, this.initial});

  final TransactionType type;
  final Category? initial;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  final _formKey = GlobalKey<FormState>();
  late final _nameCtrl = TextEditingController(text: widget.initial?.name);
  late int _icon =
      widget.initial?.iconCodePoint ??
      kCategoryIconChoices.first.icon.codePoint;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  /// Error ditampilkan di dalam sheet: SnackBar tertutup oleh sheet.
  Future<void> _run(
    Future<Category> Function(CategoryState state) action,
  ) async {
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await action(context.read<CategoryState>());
      if (mounted) navigator.pop(result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Gagal menyimpan: $e';
      });
    }
  }

  void _save() {
    if (_saving || !_formKey.currentState!.validate()) return;
    final initial = widget.initial;
    _run((state) async {
      if (initial == null) {
        return state.create(
          name: _nameCtrl.text,
          type: widget.type,
          iconCodePoint: _icon,
        );
      }
      final changed = initial.copyWith(
        name: _nameCtrl.text.trim(),
        iconCodePoint: _icon,
      );
      await state.save(changed);
      return changed;
    });
  }

  Future<void> _delete() async {
    final category = widget.initial!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus kategori ${category.name}?'),
        content: const Text(
          'Kategori ini tidak bisa dipilih lagi. Transaksi lama tetap '
          'memakai nama dan ikonnya.',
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
    await _run((state) async {
      await state.archive(category);
      return category.copyWith(archived: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final isEdit = widget.initial != null;

    return SingleChildScrollView(
      // viewInsets: sheet naik di atas keyboard.
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEdit ? 'Ubah kategori' : 'Kategori baru',
              style: text.titleLarge,
            ),
            const SizedBox(height: 16),
            const FieldLabel('Nama'),
            TextFormField(
              controller: _nameCtrl,
              maxLength: CategoryState.maxNameLength,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
              decoration: const InputDecoration(hintText: 'Mis. Kopi'),
              validator: (v) => context.read<CategoryState>().validateName(
                v,
                widget.type,
                exceptId: widget.initial?.id,
              ),
            ),
            const SizedBox(height: 12),
            const FieldLabel('Ikon'),
            GridView.extent(
              maxCrossAxisExtent: 60,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (final choice in kCategoryIconChoices)
                  _IconCell(
                    icon: choice.icon,
                    label: choice.label,
                    // Warna yang sama dengan hasilnya nanti hanya diketahui
                    // saat mengubah; kategori baru memakai warna utama.
                    accent: isEdit
                        ? categoryColor(context, widget.initial!)
                        : scheme.primary,
                    selected: choice.icon.codePoint == _icon,
                    onTap: () => setState(() => _icon = choice.icon.codePoint),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: text.bodySmall?.copyWith(color: scheme.error),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                if (isEdit) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving ? null : _delete,
                      child: const Text('Hapus'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(isEdit ? 'Simpan' : 'Buat kategori'),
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

class _IconCell extends StatelessWidget {
  const _IconCell({
    required this.icon,
    required this.label,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected
            ? accent.withValues(alpha: 0.14)
            : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected
              ? BorderSide(color: accent, width: 1.5)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Icon(
            icon,
            size: 24,
            color: selected ? accent : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

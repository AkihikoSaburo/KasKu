import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/category.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';

/// Label field form: di atas isian, 14/600 `onSurfaceVariant`.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Isian yang dipilih lewat dialog atau sheet (tanggal), bukan diketik.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.value,
    required this.color,
    required this.onTap,
    this.showArrow = false,
  });

  final String value;
  final Color color;
  final VoidCallback onTap;

  /// Panah ke bawah di kanan, untuk pilihan yang membuka sheet.
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final radius = BorderRadius.circular(16);
    return Material(
      color: color,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.event_outlined, size: 22, color: muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (showArrow) Icon(Icons.expand_more, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tombol simpan di bawah form. Selama [saving], tombol nonaktif dan
/// menampilkan "Menyimpan…".
class SaveButton extends StatelessWidget {
  const SaveButton({
    super.key,
    required this.label,
    required this.saving,
    required this.onPressed,
  });

  final String label;
  final bool saving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      onPressed: saving ? null : onPressed,
      child: saving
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
          : Text(label),
    );
  }
}

/// Grid kategori 3 kolom (pengganti dropdown), diakhiri sel "Buat baru".
class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.cellColor,
    required this.onSelected,
    required this.onCreate,
  });

  final List<Category> categories;
  final String selectedId;
  final Color cellColor;
  final ValueChanged<String> onSelected;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.3,
      children: [
        for (final c in categories)
          Builder(
            builder: (context) {
              final selected = c.id == selectedId;
              final accent = categoryColor(context, c);
              final radius = BorderRadius.circular(16);
              return Semantics(
                button: true,
                selected: selected,
                child: Material(
                  color: selected ? categoryTint(context, c) : cellColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: radius,
                    side: selected
                        ? BorderSide(color: accent, width: 1.5)
                        : BorderSide.none,
                  ),
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () => onSelected(c.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(categoryIcon(c), size: 22, color: accent),
                          const SizedBox(height: 6),
                          Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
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
            },
          ),
        _CreateCell(onTap: onCreate),
      ],
    );
  }
}

/// Sel bergaris tepi di akhir [CategoryGrid] untuk membuat kategori sendiri.
class _CreateCell extends StatelessWidget {
  const _CreateCell({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, size: 22, color: scheme.primary),
                const SizedBox(height: 6),
                Text(
                  'Buat baru',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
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

/// Nominal besar di tengah form: [leading] (mis. chip mata uang atau "Rp")
/// lalu angka `displayMedium` yang lebarnya mengikuti isi.
///
/// Pesan error ditampilkan di bawah baris dengan lebar penuh. Kalau memakai
/// error bawaan TextFormField, pesannya ikut dibatasi selebar angka sehingga
/// terpotong ("Masuk…").
class CenteredAmountField extends FormField<String> {
  CenteredAmountField({
    super.key,
    required TextEditingController controller,
    required Widget leading,
    required FormFieldValidator<String> validator,
    bool allowDecimal = false,
    TextInputAction textInputAction = TextInputAction.next,
    ValueChanged<String>? onChanged,
  }) : super(
         initialValue: controller.text,
         validator: (_) => validator(controller.text),
         builder: (state) {
           final theme = Theme.of(state.context);
           final scheme = theme.colorScheme;
           final text = theme.textTheme;
           return Column(
             children: [
               Row(
                 mainAxisAlignment: MainAxisAlignment.center,
                 children: [
                   leading,
                   const SizedBox(width: 12),
                   Flexible(
                     // Lebar mengikuti isi, supaya leading + angka tetap di
                     // tengah.
                     child: IntrinsicWidth(
                       child: ConstrainedBox(
                         constraints: const BoxConstraints(minWidth: 48),
                         child: TextField(
                           controller: controller,
                           keyboardType: TextInputType.numberWithOptions(
                             decimal: allowDecimal,
                           ),
                           inputFormatters: <TextInputFormatter>[
                             AmountInputFormatter(allowDecimal: allowDecimal),
                           ],
                           textInputAction: textInputAction,
                           style: text.displayMedium,
                           decoration: InputDecoration(
                             hintText: '0',
                             hintStyle: text.displayMedium?.copyWith(
                               color: scheme.outlineVariant,
                             ),
                             filled: false,
                             border: InputBorder.none,
                             enabledBorder: InputBorder.none,
                             focusedBorder: InputBorder.none,
                             isDense: true,
                             contentPadding: EdgeInsets.zero,
                           ),
                           onChanged: (v) {
                             state.didChange(v);
                             onChanged?.call(v);
                           },
                         ),
                       ),
                     ),
                   ),
                 ],
               ),
               if (state.hasError)
                 Padding(
                   padding: const EdgeInsets.only(top: 4),
                   child: Semantics(
                     liveRegion: true,
                     child: Text(
                       state.errorText!,
                       textAlign: TextAlign.center,
                       style: text.bodySmall?.copyWith(color: scheme.error),
                     ),
                   ),
                 ),
             ],
           );
         },
       );
}

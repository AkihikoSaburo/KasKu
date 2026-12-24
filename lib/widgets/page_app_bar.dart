import 'package:material_ui/material_ui.dart';

/// AppBar halaman yang dibuka lewat `Navigator.push`: judul di tengah dan
/// tombol kembali kotak 44 px.
class PageAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PageAppBar({super.key, required this.title, this.isForm = false});

  final String title;

  /// Halaman form berlatar warna kartu, jadi tombol kembalinya abu lembut
  /// tanpa garis. Halaman lain: tombol berwarna kartu dengan garis tepi.
  final bool isForm;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cardColor = theme.cardTheme.color;

    return AppBar(
      backgroundColor: isForm ? cardColor : null,
      centerTitle: true,
      titleTextStyle: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
      leadingWidth: 64,
      leading: Center(
        child: IconButton(
          tooltip: 'Kembali',
          constraints: BoxConstraints.tight(const Size.square(44)),
          style: IconButton.styleFrom(
            backgroundColor: isForm ? scheme.surfaceContainerLow : cardColor,
            foregroundColor: scheme.onSurface,
            side: isForm ? null : BorderSide(color: scheme.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      title: Text(title),
    );
  }
}

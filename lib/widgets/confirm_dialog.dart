import 'package:material_ui/material_ui.dart';

/// Dialog konfirmasi dengan tombol "Batal" dan "Hapus". Mengembalikan true
/// hanya kalau pengguna menekan "Hapus".
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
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
  return result ?? false;
}

/// Konfirmasi hapus transaksi, dipakai di daftar dan halaman detail.
Future<bool> confirmDeleteTransaction(BuildContext context) => confirmDelete(
  context,
  title: 'Hapus transaksi?',
  message: 'Transaksi yang dihapus tidak bisa dikembalikan.',
);

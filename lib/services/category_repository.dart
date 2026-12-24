import '../models/category.dart';

/// Kontrak penyimpanan kategori BUATAN PENGGUNA. Kategori bawaan tidak
/// disimpan (`Category.defaults`).
abstract class CategoryRepository {
  /// Semua kategori buatan pengguna sesuai urutan dibuat, termasuk yang sudah
  /// dihapus (`archived`), karena masih dipakai transaksi lama.
  Future<List<Category>> getAll();

  /// Tambah jika `id` belum ada, ganti jika sudah ada.
  Future<void> upsert(Category c);
}

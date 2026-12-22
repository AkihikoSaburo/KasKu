import '../models/budget.dart';

/// Kontrak penyimpanan anggaran.
abstract class BudgetRepository {
  Future<List<Budget>> getByMonth(int year, int month);

  /// Tambah jika `id` belum ada, ganti jika sudah ada.
  Future<void> upsert(Budget b);
  Future<void> delete(String id);
}

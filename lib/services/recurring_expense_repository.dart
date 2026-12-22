import '../models/recurring_expense.dart';

/// Kontrak penyimpanan pengeluaran wajib + catatan pembayarannya.
///
/// Untuk SQLite cukup dua tabel:
/// - `recurring_expenses` (id PK, name, amount, categoryId, dueDay, note, active)
/// - `recurring_payments` (recurringId, year, month, transactionId,
///   PRIMARY KEY (recurringId, year, month))
abstract class RecurringExpenseRepository {
  Future<List<RecurringExpense>> getAll();

  /// Tambah jika `id` belum ada, ganti jika sudah ada.
  Future<void> upsert(RecurringExpense e);

  /// Hapus tagihan beserta semua catatan pembayarannya.
  Future<void> delete(String id);

  Future<List<RecurringPayment>> getPaymentsByMonth(int year, int month);

  /// Simpan/ganti pembayaran (unik per recurringId + year + month).
  Future<void> savePayment(RecurringPayment p);

  Future<void> deletePayment(String recurringId, int year, int month);
}

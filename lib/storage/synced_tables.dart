import 'package:sqflite/sqflite.dart';

import '../models/budget.dart';
import '../models/category.dart';
import '../models/recurring_expense.dart';

/// Tabel SQLite yang disinkronkan lewat antrean `pending_docs`. Nama tabel =
/// nama subkoleksi Firestore.
enum SyncedTable {
  categories('id'),
  // ID dokumen dari kategori + bulan, bukan `id`: satu kategori hanya boleh
  // punya satu anggaran per bulan, walaupun dibuat di dua HP.
  budgets("year || '-' || month || '-' || categoryId"),
  // Sebelum recurring_payments: pembayaran menunjuk ke tagihannya.
  recurringExpenses('id', 'recurring_expenses'),
  recurringPayments(
      "recurringId || '_' || year || '-' || month", 'recurring_payments');

  const SyncedTable(this.keySql, [this._name]);

  /// Ekspresi SQL (konstan) yang menghasilkan ID dokumen dari satu baris.
  final String keySql;
  final String? _name;

  String get table => _name ?? name;

  /// Baris SQLite → isi dokumen Firestore.
  Map<String, dynamic> toCloud(Map<String, dynamic> row) => switch (this) {
        categories => Category.fromMap(row).toJson(),
        budgets => Budget.fromMap(row).toJson(),
        recurringExpenses => RecurringExpense.fromMap(row).toJson(),
        recurringPayments => RecurringPayment.fromMap(row).toJson(),
      };

  /// Isi dokumen Firestore → baris SQLite. Melempar error kalau formatnya
  /// tidak sesuai model.
  Map<String, dynamic> fromCloud(Map<String, dynamic> json) => switch (this) {
        categories => Category.fromJson(json).toMap(),
        budgets => Budget.fromJson(json).toMap(),
        recurringExpenses => RecurringExpense.fromJson(json).toMap(),
        recurringPayments => RecurringPayment.fromJson(json).toMap(),
      };

  /// ID dokumen untuk [row]; harus sama dengan hasil [keySql].
  String keyOf(Map<String, dynamic> row) => switch (this) {
        budgets => '${row['year']}-${row['month']}-${row['categoryId']}',
        categories || recurringExpenses => row['id'] as String,
        recurringPayments =>
          '${row['recurringId']}_${row['year']}-${row['month']}',
      };

  /// Masukkan baris yang cocok dengan [where] ke antrean. Untuk hapus,
  /// panggil SEBELUM barisnya dihapus. `seq` baru setiap kali, jadi perubahan
  /// saat pengiriman berlangsung tidak dianggap sudah terkirim.
  Future<void> markPending(
    DatabaseExecutor db, {
    String? where,
    List<Object?> args = const [],
  }) =>
      db.execute(
        'INSERT OR REPLACE INTO pending_docs (collection, docId) '
        'SELECT ?, $keySql FROM $table${where == null ? '' : ' WHERE $where'}',
        [table, ...args],
      );
}

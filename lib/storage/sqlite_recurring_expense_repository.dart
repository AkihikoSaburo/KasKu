import 'package:sqflite/sqflite.dart';

import '../models/recurring_expense.dart';
import '../services/recurring_expense_repository.dart';

/// [RecurringExpenseRepository] berbasis SQLite (tabel `recurring_expenses`
/// dan `recurring_payments`).
class SqliteRecurringExpenseRepository implements RecurringExpenseRepository {
  SqliteRecurringExpenseRepository(this._database);

  static const String expenses = 'recurring_expenses';
  static const String payments = 'recurring_payments';

  /// Database akun yang sedang masuk (`AccountDatabases.current`). Ditanyakan
  /// di setiap operasi karena akunnya bisa berganti.
  final Future<Database> Function() _database;

  /// Urutan tampilan diatur `RecurringExpenseState`; di sini urut rowid
  /// (urutan dibuat), sama dengan versi in-memory.
  @override
  Future<List<RecurringExpense>> getAll() async {
    final rows = await (await _database()).query(expenses, orderBy: 'rowid');
    return rows.map(RecurringExpense.fromMap).toList();
  }

  @override
  Future<void> upsert(RecurringExpense e) async {
    await (await _database()).transaction((txn) async {
      final count = await txn.update(
        expenses,
        e.toMap(),
        where: 'id = ?',
        whereArgs: [e.id],
      );
      if (count == 0) await txn.insert(expenses, e.toMap());
    });
  }

  /// Catatan pembayaran ikut terhapus lewat `ON DELETE CASCADE`.
  @override
  Future<void> delete(String id) async {
    await (await _database()).delete(expenses, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<List<RecurringPayment>> getPaymentsByMonth(int year, int month) async {
    final rows = await (await _database()).query(
      payments,
      where: 'year = ? AND month = ?',
      whereArgs: [year, month],
    );
    return rows.map(RecurringPayment.fromMap).toList();
  }

  /// Satu pembayaran per (recurringId, year, month): yang lama diganti.
  @override
  Future<void> savePayment(RecurringPayment p) async {
    await (await _database()).insert(
      payments,
      p.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deletePayment(String recurringId, int year, int month) async {
    await (await _database()).delete(
      payments,
      where: 'recurringId = ? AND year = ? AND month = ?',
      whereArgs: [recurringId, year, month],
    );
  }
}

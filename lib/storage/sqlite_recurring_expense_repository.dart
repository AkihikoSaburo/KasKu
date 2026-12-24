import 'package:sqflite/sqflite.dart';

import '../models/recurring_expense.dart';
import '../services/recurring_expense_repository.dart';
import 'synced_tables.dart';

/// [RecurringExpenseRepository] berbasis SQLite (tabel `recurring_expenses`
/// dan `recurring_payments`).
class SqliteRecurringExpenseRepository implements RecurringExpenseRepository {
  SqliteRecurringExpenseRepository(this._database, {this.onChanged});

  static const String expenses = 'recurring_expenses';
  static const String payments = 'recurring_payments';

  /// Database akun yang sedang masuk (`AccountDatabases.current`). Ditanyakan
  /// di setiap operasi karena akunnya bisa berganti.
  final Future<Database> Function() _database;

  /// Dipanggil setelah data berubah, supaya dikirim ke cloud.
  final void Function()? onChanged;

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
      await SyncedTable.recurringExpenses
          .markPending(txn, where: 'id = ?', args: [e.id]);
    });
    onChanged?.call();
  }

  /// Catatan pembayaran ikut terhapus lewat `ON DELETE CASCADE`.
  @override
  Future<void> delete(String id) async {
    await (await _database()).transaction((txn) async {
      await SyncedTable.recurringExpenses
          .markPending(txn, where: 'id = ?', args: [id]);
      await SyncedTable.recurringPayments
          .markPending(txn, where: 'recurringId = ?', args: [id]);
      await txn.delete(expenses, where: 'id = ?', whereArgs: [id]);
    });
    onChanged?.call();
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
    await (await _database()).transaction((txn) async {
      await txn.insert(
        payments,
        p.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _markPayment(txn, p.recurringId, p.year, p.month);
    });
    onChanged?.call();
  }

  @override
  Future<void> deletePayment(String recurringId, int year, int month) async {
    await (await _database()).transaction((txn) async {
      await _markPayment(txn, recurringId, year, month);
      await txn.delete(payments, where: _paymentKey, whereArgs: [
        recurringId,
        year,
        month,
      ]);
    });
    onChanged?.call();
  }

  static const String _paymentKey = 'recurringId = ? AND year = ? AND month = ?';

  Future<void> _markPayment(
    Transaction txn,
    String recurringId,
    int year,
    int month,
  ) =>
      SyncedTable.recurringPayments.markPending(
        txn,
        where: _paymentKey,
        args: [recurringId, year, month],
      );
}

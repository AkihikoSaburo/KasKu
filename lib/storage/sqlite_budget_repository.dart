import 'package:sqflite/sqflite.dart';

import '../models/budget.dart';
import '../services/budget_repository.dart';

/// [BudgetRepository] berbasis SQLite (tabel `budgets`).
class SqliteBudgetRepository implements BudgetRepository {
  SqliteBudgetRepository(this._db);

  static const String table = 'budgets';

  final Database _db;

  @override
  Future<List<Budget>> getByMonth(int year, int month) async {
    final rows = await _db.query(
      table,
      where: 'year = ? AND month = ?',
      whereArgs: [year, month],
    );
    return rows.map(Budget.fromMap).toList();
  }

  /// Update dulu; kalau belum ada baris dengan `id` itu, insert. Tidak memakai
  /// `INSERT OR REPLACE` supaya baris yang ada tidak dihapus lalu dibuat ulang.
  @override
  Future<void> upsert(Budget b) async {
    await _db.transaction((txn) async {
      final count = await txn.update(
        table,
        b.toMap(),
        where: 'id = ?',
        whereArgs: [b.id],
      );
      if (count == 0) await txn.insert(table, b.toMap());
    });
  }

  @override
  Future<void> delete(String id) async {
    await _db.delete(table, where: 'id = ?', whereArgs: [id]);
  }
}

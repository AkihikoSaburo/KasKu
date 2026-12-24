import 'package:sqflite/sqflite.dart';

import '../models/budget.dart';
import '../services/budget_repository.dart';
import 'synced_tables.dart';

/// [BudgetRepository] berbasis SQLite (tabel `budgets`).
class SqliteBudgetRepository implements BudgetRepository {
  SqliteBudgetRepository(this._database, {this.onChanged});

  static const String table = 'budgets';

  /// Database akun yang sedang masuk (`AccountDatabases.current`). Ditanyakan
  /// di setiap operasi karena akunnya bisa berganti.
  final Future<Database> Function() _database;

  /// Dipanggil setelah data berubah, supaya dikirim ke cloud.
  final void Function()? onChanged;

  @override
  Future<List<Budget>> getByMonth(int year, int month) async {
    final rows = await (await _database()).query(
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
    await (await _database()).transaction((txn) async {
      final count = await txn.update(
        table,
        b.toMap(),
        where: 'id = ?',
        whereArgs: [b.id],
      );
      if (count == 0) await txn.insert(table, b.toMap());
      await SyncedTable.budgets.markPending(txn, where: 'id = ?', args: [b.id]);
    });
    onChanged?.call();
  }

  @override
  Future<void> delete(String id) async {
    await (await _database()).transaction((txn) async {
      await SyncedTable.budgets.markPending(txn, where: 'id = ?', args: [id]);
      await txn.delete(table, where: 'id = ?', whereArgs: [id]);
    });
    onChanged?.call();
  }
}

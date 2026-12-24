import 'package:sqflite/sqflite.dart';

import '../models/category.dart';
import '../services/category_repository.dart';
import 'synced_tables.dart';

/// [CategoryRepository] berbasis SQLite (tabel `categories`).
class SqliteCategoryRepository implements CategoryRepository {
  SqliteCategoryRepository(this._database, {this.onChanged});

  static const String table = 'categories';

  /// Database akun yang sedang masuk (`AccountDatabases.current`). Ditanyakan
  /// di setiap operasi karena akunnya bisa berganti.
  final Future<Database> Function() _database;

  /// Dipanggil setelah data berubah, supaya dikirim ke cloud.
  final void Function()? onChanged;

  @override
  Future<List<Category>> getAll() async {
    final rows = await (await _database()).query(table, orderBy: 'rowid');
    return rows.map(Category.fromMap).toList();
  }

  @override
  Future<void> upsert(Category c) async {
    await (await _database()).transaction((txn) async {
      final count = await txn.update(
        table,
        c.toMap(),
        where: 'id = ?',
        whereArgs: [c.id],
      );
      if (count == 0) await txn.insert(table, c.toMap());
      await SyncedTable.categories.markPending(
        txn,
        where: 'id = ?',
        args: [c.id],
      );
    });
    onChanged?.call();
  }
}

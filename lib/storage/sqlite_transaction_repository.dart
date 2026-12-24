import 'package:sqflite/sqflite.dart';

import '../models/transaction_model.dart';
import '../services/syncable_transaction_repository.dart';

/// [SyncableTransactionRepository] berbasis SQLite (tabel `transactions`).
class SqliteTransactionRepository implements SyncableTransactionRepository {
  SqliteTransactionRepository(this._database);

  static const String table = 'transactions';

  /// Database akun yang sedang masuk (`AccountDatabases.current`). Ditanyakan
  /// di setiap operasi karena akunnya bisa berganti.
  final Future<Database> Function() _database;

  /// Transaksi dengan `date` di [year]-[month], terbaru dulu. Rentang
  /// [awal bulan, awal bulan berikutnya) dalam waktu lokal.
  @override
  Future<List<TransactionModel>> getByMonth(int year, int month) async {
    final start = DateTime(year, month).millisecondsSinceEpoch;
    final end = DateTime(year, month + 1).millisecondsSinceEpoch;
    final rows = await (await _database()).query(
      table,
      where: 'date >= ? AND date < ?',
      whereArgs: [start, end],
      orderBy: 'date DESC',
    );
    return rows.map(TransactionModel.fromMap).toList();
  }

  @override
  Future<void> add(TransactionModel t) async {
    await (await _database()).insert(
      table,
      t.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  @override
  Future<void> update(TransactionModel t) async {
    final count = await (await _database()).update(
      table,
      t.toMap(),
      where: 'id = ?',
      whereArgs: [t.id],
    );
    if (count == 0) throw StateError('Transaksi ${t.id} tidak ditemukan');
  }

  @override
  Future<void> delete(String id) async {
    await (await _database()).delete(table, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<List<TransactionModel>> getDrafts() async {
    final rows = await (await _database()).query(
      table,
      where: 'syncStatus = ?',
      whereArgs: [SyncStatus.draft.name],
      orderBy: 'updatedAt ASC',
    );
    return rows.map(TransactionModel.fromMap).toList();
  }

  @override
  Future<void> markSynced(String id, {required DateTime updatedAt}) async {
    await (await _database()).update(
      table,
      {'syncStatus': SyncStatus.synced.name},
      where: 'id = ? AND updatedAt = ?',
      whereArgs: [id, updatedAt.millisecondsSinceEpoch],
    );
  }

  @override
  Future<int> restore(Future<List<TransactionModel>> Function() fetch) async {
    final db = await _database(); // sebelum fetch, lihat kontraknya
    final items = await fetch();
    return db.transaction((txn) async {
      var changed = 0;
      for (final t in items) {
        final row = t.copyWith(syncStatus: SyncStatus.synced).toMap();
        final updated = await txn.update(
          table,
          row,
          where: 'id = ? AND syncStatus = ? AND updatedAt < ?',
          whereArgs: [
            t.id,
            SyncStatus.synced.name,
            t.updatedAt.millisecondsSinceEpoch,
          ],
        );
        if (updated > 0) {
          changed++;
          continue;
        }
        final existing = await txn.query(
          table,
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [t.id],
        );
        if (existing.isEmpty) {
          await txn.insert(table, row);
          changed++;
        }
      }
      return changed;
    });
  }
}

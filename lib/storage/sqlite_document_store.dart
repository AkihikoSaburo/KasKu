import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../services/syncable_document_store.dart';
import 'synced_tables.dart';

/// [SyncableDocumentStore] berbasis SQLite (tabel `pending_docs`).
///
/// Antrean diisi `SqliteBudgetRepository` dan `SqliteRecurringExpenseRepository`
/// dalam transaksi database yang sama dengan perubahannya.
class SqliteDocumentStore extends SyncableDocumentStore {
  SqliteDocumentStore(this._database);

  final Future<Database> Function() _database;

  /// Diberikan ke repository supaya perubahan memicu sinkronisasi.
  void notifyChanged() => onChanged?.call();

  @override
  Future<({int sent, int failed})> push(
    Future<void> Function(PendingDocument doc) send,
  ) async {
    final db = await _database();
    final queue = await db.query('pending_docs', orderBy: 'seq');
    var sent = 0;
    for (final entry in queue) {
      final table = SyncedTable.values
          .firstWhere((t) => t.table == entry['collection']);
      final id = entry['docId']! as String;
      final rows = await db.query(
        table.table,
        where: '${table.keySql} = ?',
        whereArgs: [id],
      );
      try {
        await send(PendingDocument(
          collection: table.table,
          id: id,
          data: rows.isEmpty ? null : table.toCloud(rows.first),
        ));
      } on TimeoutException {
        // Server tidak bisa dihubungi: sisanya pasti ikut timeout.
        debugPrint('Sinkron ${table.table} timeout, dicoba lagi nanti');
        break;
      } catch (e) {
        debugPrint('Sinkron ${table.table}/$id gagal, dicoba lagi nanti: $e');
        continue;
      }
      await db.delete(
        'pending_docs',
        where: 'seq = ?',
        whereArgs: [entry['seq']],
      );
      sent++;
    }
    return (sent: sent, failed: queue.length - sent);
  }

  @override
  Future<int> restore(
    Future<List<Map<String, dynamic>>> Function(String collection) fetch,
  ) async {
    final db = await _database(); // sebelum fetch, lihat kontraknya
    final cloud = {
      for (final t in SyncedTable.values) t: await fetch(t.table),
    };
    return db.transaction((txn) async {
      var changed = 0;
      for (final MapEntry(key: table, value: docs) in cloud.entries) {
        for (final json in docs) {
          if (await _restoreOne(txn, table, json)) changed++;
        }
      }
      return changed;
    });
  }

  Future<bool> _restoreOne(
    Transaction txn,
    SyncedTable table,
    Map<String, dynamic> json,
  ) async {
    final Map<String, dynamic> row;
    try {
      row = table.fromCloud(json);
    } catch (e) {
      debugPrint('Dokumen ${table.table} tidak valid dilewati: $e');
      return false;
    }
    final key = table.keyOf(row);

    final pending = await txn.query(
      'pending_docs',
      where: 'collection = ? AND docId = ?',
      whereArgs: [table.table, key],
    );
    if (pending.isNotEmpty) return false; // perubahan di HP lebih baru

    if (table == SyncedTable.recurringPayments) {
      final parent = await txn.query(
        SyncedTable.recurringExpenses.table,
        where: 'id = ?',
        whereArgs: [row['recurringId']],
      );
      if (parent.isEmpty) return false; // tagihannya sudah dihapus
    }

    final existing = await txn.query(
      table.table,
      where: '${table.keySql} = ?',
      whereArgs: [key],
    );
    if (existing.isEmpty) {
      await txn.insert(table.table, row);
      return true;
    }
    if (mapEquals(existing.first, row)) return false;
    // Update, bukan REPLACE: REPLACE pada tagihan ikut menghapus catatan
    // bayarnya (ON DELETE CASCADE).
    await txn.update(
      table.table,
      row,
      where: '${table.keySql} = ?',
      whereArgs: [key],
    );
    return true;
  }
}

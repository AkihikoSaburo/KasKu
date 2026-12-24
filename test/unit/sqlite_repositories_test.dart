import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/budget.dart';
import 'package:kasku/models/recurring_expense.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/services/in_memory_transaction_repository.dart';
import 'package:kasku/services/syncable_transaction_repository.dart';
import 'package:kasku/storage/kasku_database.dart';
import 'package:kasku/storage/sqlite_budget_repository.dart';
import 'package:kasku/storage/sqlite_recurring_expense_repository.dart';
import 'package:kasku/storage/sqlite_transaction_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// SQLite sungguhan lewat FFI (sqlite3 sistem), tanpa plugin Android.
void main() {
  sqfliteFfiInit();

  late Database db;

  setUp(() async {
    db = await KasKuDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });

  tearDown(() => db.close());

  TransactionModel tx(
    String id,
    DateTime date, {
    double amount = 10000,
    SyncStatus syncStatus = SyncStatus.draft,
    DateTime? updatedAt,
    String? note,
  }) => TransactionModel(
    id: id,
    amount: amount,
    currency: 'IDR',
    amountIdr: amount,
    categoryId: 'makan',
    type: TransactionType.expense,
    date: date,
    note: note,
    syncStatus: syncStatus,
    updatedAt: updatedAt ?? DateTime(2026, 5, 1, 8),
  );

  group('SqliteTransactionRepository', () {
    late SqliteTransactionRepository repo;
    setUp(() => repo = SqliteTransactionRepository(() async => db));

    test('add lalu getByMonth mengembalikan data yang sama persis', () async {
      final t = tx('a', DateTime(2026, 5, 10, 12, 30), note: 'Nasi kuning');
      await repo.add(t);
      expect(await repo.getByMonth(2026, 5), [t]);
    });

    test(
      'getByMonth hanya bulan itu (batas awal dan akhir), terbaru dulu',
      () async {
        await repo.add(tx('awal', DateTime(2026, 5, 1)));
        await repo.add(tx('akhir', DateTime(2026, 5, 31, 23, 59, 59, 999)));
        await repo.add(tx('april', DateTime(2026, 4, 30, 23, 59)));
        await repo.add(tx('juni', DateTime(2026, 6, 1)));

        final mei = await repo.getByMonth(2026, 5);
        expect(mei.map((t) => t.id), ['akhir', 'awal']);
      },
    );

    test('update mengganti isi, error kalau id tidak ada', () async {
      await repo.add(tx('a', DateTime(2026, 5, 2)));
      await repo.update(tx('a', DateTime(2026, 5, 2), amount: 25000));

      final [updated] = await repo.getByMonth(2026, 5);
      expect(updated.amount, 25000);
      expect(
        () => repo.update(tx('tidak-ada', DateTime(2026, 5, 2))),
        throwsStateError,
      );
    });

    test('delete menghapus transaksi', () async {
      await repo.add(tx('a', DateTime(2026, 5, 2)));
      await repo.delete('a');
      expect(await repo.getByMonth(2026, 5), isEmpty);
    });

    test('nilai berisi SQL disimpan apa adanya (query berparameter)', () async {
      const nakal = "x'); DROP TABLE transactions; --";
      await repo.add(tx(nakal, DateTime(2026, 5, 3), note: nakal));

      final [saved] = await repo.getByMonth(2026, 5);
      expect(saved.id, nakal);
      expect(saved.note, nakal);
    });

    test('getDrafts hanya draft, terlama dulu', () async {
      await repo.add(
        tx('baru', DateTime(2026, 5, 1), updatedAt: DateTime(2026, 5, 3)),
      );
      await repo.add(
        tx('lama', DateTime(2026, 5, 1), updatedAt: DateTime(2026, 5, 2)),
      );
      await repo.add(
        tx('sudah', DateTime(2026, 5, 1), syncStatus: SyncStatus.synced),
      );

      final drafts = await repo.getDrafts();
      expect(drafts.map((t) => t.id), ['lama', 'baru']);
    });

    test('markSynced menandai synced kalau updatedAt cocok', () async {
      final t = tx('a', DateTime(2026, 5, 1));
      await repo.add(t);

      await repo.markSynced('a', updatedAt: t.updatedAt);

      expect(await repo.getDrafts(), isEmpty);
      final [saved] = await repo.getByMonth(2026, 5);
      expect(saved.syncStatus, SyncStatus.synced);
    });

    test('markSynced tidak menimpa editan yang lebih baru', () async {
      final sent = tx('a', DateTime(2026, 5, 1));
      await repo.add(sent);
      // Diedit lagi saat pengiriman versi lama masih berjalan.
      await repo.update(
        sent.copyWith(amount: 99000, updatedAt: DateTime(2026, 5, 1, 9)),
      );

      await repo.markSynced('a', updatedAt: sent.updatedAt);

      final [draft] = await repo.getDrafts();
      expect(draft.amount, 99000);
    });
  });

  // Aturan yang sama untuk SQLite (aplikasi) dan in-memory (dipakai test).
  for (final (name, create) in [
    ('SQLite', () => SqliteTransactionRepository(() async => db)),
    ('in-memory', InMemoryTransactionRepository.new),
  ]) {
    test('restore $name: data HP yang lebih penting tidak tertimpa', () async {
      final SyncableTransactionRepository repo = create();
      TransactionModel at(String id, int hour, double amount, SyncStatus s) =>
          tx(id, DateTime(2026, 5, 3),
              amount: amount, syncStatus: s, updatedAt: DateTime(2026, 5, 3, hour));
      await repo.add(at('draft', 8, 1, SyncStatus.draft));
      await repo.add(at('usang', 8, 1, SyncStatus.synced));
      await repo.add(at('sama', 8, 1, SyncStatus.synced));
      await repo.add(at('hanya-hp', 8, 1, SyncStatus.synced));

      final changed = await repo.restore(() async => [
            at('draft', 9, 2, SyncStatus.synced),
            at('usang', 9, 2, SyncStatus.synced),
            at('sama', 8, 1, SyncStatus.synced),
            at('baru', 9, 2, SyncStatus.draft),
          ]);

      expect(changed, 2); // usang + baru
      final items = {
        for (final t in await repo.getByMonth(2026, 5)) t.id: t,
      };
      expect(items.length, 5);
      expect(items['draft']!.amount, 1); // editan di HP belum terkirim
      expect(items['draft']!.syncStatus, SyncStatus.draft);
      expect(items['usang']!.amount, 2);
      expect(items['baru']!.syncStatus, SyncStatus.synced);
      expect(items['hanya-hp'], isNotNull);
    });
  }

  group('SqliteBudgetRepository', () {
    late SqliteBudgetRepository repo;
    setUp(() => repo = SqliteBudgetRepository(() async => db));

    const makanMei = Budget(
      id: 'b1',
      categoryId: 'makan',
      year: 2026,
      month: 5,
      limit: 600000,
    );

    test('upsert menambah lalu mengganti (kolom "limit")', () async {
      await repo.upsert(makanMei);
      await repo.upsert(makanMei.copyWith(limit: 750000));

      expect(await repo.getByMonth(2026, 5), [
        makanMei.copyWith(limit: 750000),
      ]);
    });

    test('getByMonth memfilter bulan, delete menghapus', () async {
      await repo.upsert(makanMei);
      await repo.upsert(makanMei.copyWith(id: 'b2', month: 6));

      expect(await repo.getByMonth(2026, 6), hasLength(1));
      await repo.delete('b1');
      expect(await repo.getByMonth(2026, 5), isEmpty);
    });
  });

  group('SqliteRecurringExpenseRepository', () {
    late SqliteRecurringExpenseRepository repo;
    setUp(() => repo = SqliteRecurringExpenseRepository(() async => db));

    const kos = RecurringExpense(
      id: 'rec-kos',
      name: 'Bayar kos',
      amount: 700000,
      categoryId: 'kos',
      dueDay: 5,
    );
    const wifi = RecurringExpense(
      id: 'rec-wifi',
      name: 'WiFi',
      amount: 150000,
      categoryId: 'kos',
      dueDay: 20,
      note: 'Paket 20 Mbps',
    );
    RecurringPayment pay(String id, int month, String trx) => RecurringPayment(
      recurringId: id,
      year: 2026,
      month: month,
      transactionId: trx,
    );

    test('upsert menambah dan mengganti, urutan dibuat tetap', () async {
      await repo.upsert(kos);
      await repo.upsert(wifi);
      await repo.upsert(kos.copyWith(amount: 750000, active: false));

      expect(await repo.getAll(), [
        kos.copyWith(amount: 750000, active: false),
        wifi,
      ]);
    });

    test('savePayment mengganti pembayaran di bulan yang sama', () async {
      await repo.upsert(kos);
      await repo.savePayment(pay('rec-kos', 5, 'trx-1'));
      await repo.savePayment(pay('rec-kos', 5, 'trx-2'));
      await repo.savePayment(pay('rec-kos', 6, 'trx-3'));

      final mei = await repo.getPaymentsByMonth(2026, 5);
      expect(mei.single.transactionId, 'trx-2');
    });

    test('deletePayment hanya bulan itu', () async {
      await repo.upsert(kos);
      await repo.savePayment(pay('rec-kos', 5, 'trx-1'));
      await repo.savePayment(pay('rec-kos', 6, 'trx-2'));

      await repo.deletePayment('rec-kos', 2026, 5);

      expect(await repo.getPaymentsByMonth(2026, 5), isEmpty);
      expect(await repo.getPaymentsByMonth(2026, 6), hasLength(1));
    });

    test('hapus tagihan ikut menghapus pembayarannya', () async {
      await repo.upsert(kos);
      await repo.upsert(wifi);
      await repo.savePayment(pay('rec-kos', 5, 'trx-1'));
      await repo.savePayment(pay('rec-wifi', 5, 'trx-2'));

      await repo.delete('rec-kos');

      expect(await repo.getAll(), [wifi]);
      final mei = await repo.getPaymentsByMonth(2026, 5);
      expect(mei.single.recurringId, 'rec-wifi');
    });
  });

  test('data tetap ada setelah database ditutup dan dibuka ulang', () async {
    final dir = await Directory.systemTemp.createTemp('kasku_db_test');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, KasKuDatabase.fileName);

    final first = await KasKuDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    await SqliteTransactionRepository(() async => first).add(tx('a', DateTime(2026, 5, 1)));
    await first.close();

    final reopened = await KasKuDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    addTearDown(reopened.close);
    final rows = await SqliteTransactionRepository(() async => reopened)
        .getByMonth(2026, 5);
    expect(rows.map((t) => t.id), ['a']);
  });
}

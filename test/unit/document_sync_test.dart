import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/budget.dart';
import 'package:kasku/models/category.dart';
import 'package:kasku/models/recurring_expense.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/services/in_memory_transaction_repository.dart';
import 'package:kasku/services/sync_service.dart';
import 'package:kasku/state/budget_state.dart';
import 'package:kasku/state/recurring_expense_state.dart';
import 'package:kasku/state/transaction_state.dart';
import 'package:kasku/storage/kasku_database.dart';
import 'package:kasku/storage/sqlite_budget_repository.dart';
import 'package:kasku/storage/sqlite_category_repository.dart';
import 'package:kasku/storage/sqlite_document_store.dart';
import 'package:kasku/storage/sqlite_recurring_expense_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_cloud_transaction_service.dart';

/// Anggaran, tagihan, dan kategori ikut akun: antrean SQLite → cloud → HP lain.
void main() {
  sqfliteFfiInit();

  const kos = RecurringExpense(
    id: 'kos',
    name: 'Bayar kos',
    amount: 700000,
    categoryId: 'kos',
    dueDay: 5,
  );
  const lunas = RecurringPayment(
    recurringId: 'kos',
    year: 2026,
    month: 5,
    transactionId: 'tx-kos',
  );
  const kopi = Category(
    id: 'kopi',
    name: 'Kopi',
    type: TransactionType.expense,
    iconCodePoint: 1,
  );
  Budget makan(double limit, {String id = 'b1'}) => Budget(
        id: id,
        categoryId: 'makan',
        year: 2026,
        month: 5,
        limit: limit,
      );

  late FakeCloudTransactionService cloud;
  setUp(() => cloud = FakeCloudTransactionService());

  /// Satu "HP": database sendiri, cloud yang sama.
  Future<_Phone> phone() async {
    // File sendiri: `:memory:` dibagi semua koneksi dalam satu proses.
    final dir = Directory.systemTemp.createTempSync('kasku_hp_');
    final db = await KasKuDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: p.join(dir.path, 'kasku.db'),
    );
    addTearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });
    return _Phone(db, cloud);
  }

  test('pasang ulang: anggaran, tagihan, dan status lunas kembali', () async {
    final lama = await phone();
    await lama.budgets.upsert(makan(500000));
    await lama.recurring.upsert(kos);
    await lama.recurring.savePayment(lunas);
    expect((await lama.service.pushDocuments()).sent, 3);
    expect(cloud.documents['budgets']!.keys, ['2026-5-makan']);

    final baru = await phone();
    expect(await baru.service.restoreDocuments(), 3);
    expect(await baru.budgets.getByMonth(2026, 5), [makan(500000)]);
    expect(await baru.recurring.getAll(), [kos]);
    expect(
      (await baru.recurring.getPaymentsByMonth(2026, 5)).single.transactionId,
      'tx-kos',
    );
    // Data dari cloud tidak dikirim balik, dan tidak dihitung dua kali.
    expect((await baru.service.pushDocuments()).sent, 0);
    expect(await baru.service.restoreDocuments(), 0);
  });

  test('hapus saat offline: ikut terhapus di cloud setelah online', () async {
    final hp = await phone();
    await hp.budgets.upsert(makan(500000));
    await hp.recurring.upsert(kos);
    await hp.recurring.savePayment(lunas);
    await hp.service.pushDocuments();

    // Belum terkirim apa pun di sini, seperti saat offline.
    await hp.budgets.delete('b1');
    await hp.recurring.delete('kos'); // catatan bayarnya ikut terhapus
    expect(await hp.service.restoreDocuments(), 0); // tidak muncul lagi
    expect(await hp.recurring.getAll(), isEmpty);

    await hp.service.pushDocuments();
    expect(cloud.documents.values.every((docs) => docs.isEmpty), isTrue);
  });

  test('ditolak server: tetap di antrean, yang lain terkirim', () async {
    final hp = await phone();
    await hp.budgets.upsert(makan(500000));
    await hp.recurring.upsert(kos);
    cloud.rejectedIds.add('2026-5-makan');

    final first = await hp.service.pushDocuments();
    expect((first.sent, first.failed), (1, 1));
    cloud.rejectedIds.clear();
    final second = await hp.service.pushDocuments();
    expect((second.sent, second.failed), (1, 0));
  });

  test('diubah saat sedang dikirim: perubahan terakhir ikut dikirim',
      () async {
    final hp = await phone();
    await hp.budgets.upsert(makan(500000));
    cloud.gate = Completer<void>();
    final sending = hp.service.pushDocuments();
    await pumpEventQueue();
    await hp.budgets.upsert(makan(750000));
    cloud.gate!.complete();
    await sending;

    await hp.service.pushDocuments();
    expect(cloud.documents['budgets']!['2026-5-makan']!['limit'], 750000);
  });

  test('restore: perubahan di HP menang, tagihan diperbarui tetap lunas',
      () async {
    final hp = await phone();
    await hp.recurring.upsert(kos);
    await hp.recurring.savePayment(lunas);
    await hp.service.pushDocuments();
    await hp.budgets.upsert(makan(100000, id: 'dibuat-di-hp-ini'));

    cloud.documents['budgets'] = {
      '2026-5-makan': makan(900000, id: 'dari-hp-lain').toJson(),
      'rusak': {'id': 'rusak'},
    };
    cloud.documents['recurring_expenses']!['kos'] =
        kos.copyWith(amount: 800000).toJson();

    expect(await hp.service.restoreDocuments(), 1);
    final budgets = await hp.budgets.getByMonth(2026, 5);
    expect(budgets.single.limit, 100000);
    expect((await hp.recurring.getAll()).single.amount, 800000);
    expect(await hp.recurring.getPaymentsByMonth(2026, 5), hasLength(1));
  });

  test('database versi 1: data lama masuk antrean, tidak ada yang hilang',
      () async {
    final dir = Directory.systemTemp.createTempSync('kasku_v1_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = p.join(dir.path, 'v1.db');
    // Bentuk versi 1 = versi sekarang tanpa tabel antrean dan kategori.
    final v1 = await KasKuDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    final old = _Phone(v1, cloud);
    await old.budgets.upsert(makan(500000));
    await old.recurring.upsert(kos);
    await old.recurring.savePayment(lunas);
    await v1.execute('DROP TABLE pending_docs');
    await v1.execute('DROP TABLE categories');
    await v1.setVersion(1);
    await v1.close();

    final db = await KasKuDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    final hp = _Phone(db, cloud);
    expect(await hp.recurring.getAll(), [kos]);
    expect((await hp.service.pushDocuments()).sent, 3);
    await db.close();
  });

  test('database versi 2: antrean tetap ada, kategori bisa dibuat', () async {
    final dir = Directory.systemTemp.createTempSync('kasku_v2_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = p.join(dir.path, 'v2.db');
    final v2 = await KasKuDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    await _Phone(v2, cloud).budgets.upsert(makan(500000));
    await v2.execute('DROP TABLE categories');
    await v2.setVersion(2);
    await v2.close();

    final db = await KasKuDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    final hp = _Phone(db, cloud);
    await hp.categories.upsert(kopi);
    expect((await hp.service.pushDocuments()).sent, 2);
    expect(await hp.categories.getAll(), [kopi]);
    await db.close();
  });

  test('kategori buatan sendiri ikut akun, termasuk yang sudah dihapus',
      () async {
    final lama = await phone();
    await lama.categories.upsert(kopi);
    await lama.service.pushDocuments();

    final baru = await phone();
    expect(await baru.service.restoreDocuments(), 1);
    expect(await baru.categories.getAll(), [kopi]);

    await lama.categories.upsert(kopi.copyWith(archived: true));
    await lama.service.pushDocuments();
    expect(await baru.service.restoreDocuments(), 1);
    expect((await baru.categories.getAll()).single.archived, isTrue);
  });

  test('SyncController: perubahan terkirim sendiri, data pulih tampil di layar',
      () async {
    cloud.documents['budgets'] = {'2026-5-makan': makan(500000).toJson()};
    cloud.docs['tx-kos'] = TransactionModel(
      id: 'tx-kos',
      amount: 700000,
      currency: 'IDR',
      amountIdr: 700000,
      categoryId: 'kos',
      type: TransactionType.expense,
      date: DateTime(2026, 5, 5),
      updatedAt: DateTime(2026, 5, 5),
    );
    cloud.documents['recurring_expenses'] = {'kos': kos.toJson()};
    cloud.documents['recurring_payments'] = {'kos_2026-5': lunas.toJson()};

    final hp = await phone();
    final transactions =
        TransactionState(hp.transactions, initialMonth: DateTime(2026, 5));
    final budgets = BudgetState(hp.budgets)..bindTo(transactions);
    final recurring = RecurringExpenseState(hp.recurring)
      ..bindTo(transactions);
    final controller = SyncController(
      service: hp.service,
      repository: hp.transactions,
      transactions: transactions,
      debounce: Duration.zero,
    );
    addTearDown(() {
      controller.dispose();
      recurring.dispose();
      budgets.dispose();
      transactions.dispose();
    });

    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 400 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(done(), isTrue);
    }

    controller.start();
    await until(() => budgets.budgetFor('makan') != null);
    await until(() => recurring.paymentFor('kos')?.id == 'tx-kos');

    await budgets.setLimit('kos', 800000);
    await until(() => cloud.documents['budgets']!.containsKey('2026-5-kos'));
  });
}

class _Phone {
  _Phone(Database db, FakeCloudTransactionService cloud) {
    final store = SqliteDocumentStore(() async => db);
    budgets =
        SqliteBudgetRepository(() async => db, onChanged: store.notifyChanged);
    recurring = SqliteRecurringExpenseRepository(() async => db,
        onChanged: store.notifyChanged);
    categories = SqliteCategoryRepository(() async => db,
        onChanged: store.notifyChanged);
    transactions = SyncingTransactionRepository(InMemoryTransactionRepository());
    service = SyncService(
      repository: transactions,
      cloud: cloud,
      documents: store,
    );
  }

  late final SqliteBudgetRepository budgets;
  late final SqliteCategoryRepository categories;
  late final SqliteRecurringExpenseRepository recurring;
  late final SyncingTransactionRepository transactions;
  late final SyncService service;
}

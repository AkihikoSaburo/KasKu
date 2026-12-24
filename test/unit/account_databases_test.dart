import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/recurring_expense.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/services/auth_service.dart';
import 'package:kasku/state/auth_state.dart';
import 'package:kasku/state/budget_state.dart';
import 'package:kasku/state/recurring_expense_state.dart';
import 'package:kasku/state/transaction_state.dart';
import 'package:kasku/storage/account_databases.dart';
import 'package:kasku/storage/kasku_database.dart';
import 'package:kasku/storage/sqlite_budget_repository.dart';
import 'package:kasku/storage/sqlite_recurring_expense_repository.dart';
import 'package:kasku/storage/sqlite_transaction_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Data tiap akun terpisah di HP yang sama (SQLite sungguhan lewat FFI).
void main() {
  sqfliteFfiInit();

  late Directory dir;
  String? uid;
  late AccountDatabases databases;

  AccountDatabases build() => AccountDatabases(
        currentUid: () => uid,
        factory: databaseFactoryFfiNoIsolate,
        directory: dir.path,
      );

  setUp(() {
    dir = Directory.systemTemp.createTempSync('kasku_akun_');
    uid = null;
    databases = build();
  });

  tearDown(() async {
    for (final f in dir.listSync().whereType<File>()) {
      await databaseFactoryFfiNoIsolate.deleteDatabase(f.path);
    }
    dir.deleteSync(recursive: true);
  });

  TransactionModel tx(String id) => TransactionModel(
        id: id,
        amount: 10000,
        currency: 'IDR',
        amountIdr: 10000,
        categoryId: 'makan',
        type: TransactionType.expense,
        date: DateTime(2026, 5, 3),
        updatedAt: DateTime(2026, 5, 3),
      );

  group('AccountDatabases', () {
    late SqliteTransactionRepository repo;
    setUp(() => repo = SqliteTransactionRepository(databases.current));

    Future<List<String>> ids() async =>
        [for (final t in await repo.getByMonth(2026, 5)) t.id];

    test('akun lain tidak melihat data, akun lama tetap punya datanya',
        () async {
      uid = 'A';
      await repo.add(tx('milik-a'));

      uid = 'B';
      expect(await ids(), isEmpty);
      expect(await repo.getDrafts(), isEmpty); // tidak terkirim ke cloud B
      await repo.add(tx('milik-b'));

      uid = 'A';
      expect(await ids(), ['milik-a']);
    });

    test('belum masuk: kosong dan tidak membuat file', () async {
      expect(await ids(), isEmpty);
      expect(dir.listSync(), isEmpty);
    });

    test('akun berganti saat data cloud diunduh: tidak masuk ke akun lain',
        () async {
      uid = 'A';
      final download = Completer<List<TransactionModel>>();
      final restoring = repo.restore(() => download.future);
      await pumpEventQueue();

      uid = 'B';
      download.complete([tx('milik-a')]);
      expect(await restoring, 1);
      expect(await ids(), isEmpty);

      uid = 'A';
      expect(await ids(), ['milik-a']);
    });

    test('kasku.db versi lama menjadi milik akun pertama saja', () async {
      final legacy = await KasKuDatabase.open(
        factory: databaseFactoryFfiNoIsolate,
        path: p.join(dir.path, KasKuDatabase.fileName),
      );
      await SqliteTransactionRepository(() async => legacy).add(tx('lama'));
      await legacy.close();

      uid = 'A';
      expect(await ids(), ['lama']);
      uid = 'B';
      expect(await ids(), isEmpty);
      expect(
        File(p.join(dir.path, KasKuDatabase.fileName)).existsSync(),
        isFalse,
      );
    });
  });

  test('ganti akun: transaksi, anggaran, dan tagihan di layar ikut berganti',
      () async {
    final service = InMemoryAuthService();
    final auth = AuthState(service);
    databases = AccountDatabases(
      currentUid: () => service.currentUser?.uid,
      factory: databaseFactoryFfiNoIsolate,
      directory: dir.path,
    );
    final transactions = TransactionState(
      SqliteTransactionRepository(databases.current),
      initialMonth: DateTime(2026, 5),
    )..bindTo(auth);
    final budgets = BudgetState(SqliteBudgetRepository(databases.current))
      ..bindTo(transactions);
    final recurring = RecurringExpenseState(
      SqliteRecurringExpenseRepository(databases.current),
    )..bindTo(transactions);
    addTearDown(() {
      recurring.dispose();
      budgets.dispose();
      transactions.dispose();
      auth.dispose();
    });

    Future<void> settle() async {
      await pumpEventQueue();
      while (transactions.isLoading || budgets.isLoading ||
          recurring.isLoading) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }

    await auth.login('surya@kasku.id', 'rahasia1');
    await settle();
    await transactions.add(tx('milik-surya'));
    await budgets.setLimit('makan', 50000);
    await recurring.upsert(const RecurringExpense(
      id: 'kos',
      name: 'Bayar kos',
      amount: 700000,
      categoryId: 'kos',
      dueDay: 5,
    ));
    await settle();

    await auth.logout();
    // Langsung kosong, tidak menunggu database.
    expect(transactions.items, isEmpty);
    expect(budgets.budgets, isEmpty);
    expect(recurring.expenses, isEmpty);

    await auth.loginWithGoogle();
    await settle();
    expect(transactions.items, isEmpty);
    expect(budgets.budgets, isEmpty);
    expect(recurring.expenses, isEmpty);

    await auth.logout();
    await auth.login('surya@kasku.id', 'rahasia1');
    await settle();
    expect(transactions.items.single.id, 'milik-surya');
    expect(budgets.budgets.single.limit, 50000);
    expect(recurring.expenses.single.id, 'kos');
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/services/cloud_transaction_service.dart';
import 'package:kasku/services/in_memory_transaction_repository.dart';
import 'package:kasku/services/sync_service.dart';
import 'package:kasku/state/transaction_state.dart';
import 'package:kasku/widgets/cloud_sync_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers/fake_cloud_transaction_service.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  late FakeCloudTransactionService cloud;
  late SyncController controller;

  /// Kartu dengan satu draft yang belum terkirim. Pemicu otomatis tidak
  /// dinyalakan, jadi sinkronisasi hanya berjalan saat tombol ditekan.
  Future<void> pumpCard(WidgetTester tester) async {
    cloud = FakeCloudTransactionService();
    final repo = SyncingTransactionRepository(
      InMemoryTransactionRepository([
        TransactionModel(
          id: 'a',
          amount: 10000,
          currency: 'IDR',
          amountIdr: 10000,
          categoryId: 'makan',
          type: TransactionType.expense,
          date: DateTime(2026, 5, 3),
          updatedAt: DateTime(2026, 5, 3),
        ),
      ]),
    );
    final transactions =
        TransactionState(repo, initialMonth: DateTime(2026, 5));
    controller = SyncController(
      service: SyncService(repository: repo, cloud: cloud),
      repository: repo,
      transactions: transactions,
    );
    addTearDown(transactions.dispose);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<CloudTransactionService?>.value(value: cloud),
          Provider<SyncController?>.value(value: controller),
        ],
        child: const MaterialApp(home: Scaffold(body: CloudSyncCard())),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapSync(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Sinkronkan sekarang'));
    await tester.pumpAndSettle();
  }

  testWidgets('tombol sinkron: terkirim, lalu semua sudah tersinkron',
      (tester) async {
    await pumpCard(tester);

    await tapSync(tester);
    expect(find.text('1 transaksi terkirim ke cloud'), findsOneWidget);

    await tester.pumpAndSettle(const Duration(seconds: 5)); // SnackBar hilang
    await tapSync(tester);
    expect(find.text('Semua transaksi sudah tersinkron'), findsOneWidget);
  });

  testWidgets('tombol sinkron saat putaran lain berjalan: pesan masih berjalan',
      (tester) async {
    await pumpCard(tester);
    cloud.gate = Completer<void>();
    unawaited(controller.syncNow()); // putaran otomatis menunggu server
    await tester.pump();

    await tapSync(tester);
    expect(
      find.text('Sinkronisasi masih berjalan, sisanya dikirim setelah ini'),
      findsOneWidget,
    );
    expect(find.text('Semua transaksi sudah tersinkron'), findsNothing);

    cloud.gate!.complete();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(cloud.docs.keys, ['a']);
  });

  testWidgets('tombol sinkron: data cloud dipulihkan → jumlahnya ditampilkan',
      (tester) async {
    await pumpCard(tester);
    cloud.docs['b'] = TransactionModel(
      id: 'b',
      amount: 5000,
      currency: 'IDR',
      amountIdr: 5000,
      categoryId: 'makan',
      type: TransactionType.expense,
      date: DateTime(2026, 5, 4),
      updatedAt: DateTime(2026, 5, 4),
    );

    await tapSync(tester);
    expect(find.text('1 transaksi dipulihkan dari cloud'), findsOneWidget);
  });
}

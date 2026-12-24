import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasku/app.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/pages/dashboard_page.dart';
import 'package:kasku/pages/home_shell.dart';
import 'package:kasku/pages/transaction_detail_page.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_budget_repository.dart';
import '../helpers/fake_recurring_expense_repository.dart';
import '../helpers/fake_transaction_repository.dart';

Widget buildApp({bool loggedIn = true, Widget child = const KasKuApp()}) {
  return AppProviders(
    transactionRepository: FakeTransactionRepository(),
    budgetRepository: FakeBudgetRepository(),
    recurringExpenseRepository: FakeRecurringExpenseRepository(),
    // Tidak ada request jaringan sungguhan di test.
    httpClient: MockClient((_) async => http.Response('{}', 500)),
    startLoggedIn: loggedIn,
    initialMonth: DateTime(2026, 5),
    child: child,
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('belum login → tampil LoginPage dengan validasi', (tester) async {
    await tester.pumpWidget(buildApp(loggedIn: false));
    await tester.pumpAndSettle();

    expect(find.text('Masuk'), findsOneWidget);
    await tester.tap(find.text('Masuk'));
    await tester.pump();
    expect(find.text('Email wajib diisi'), findsOneWidget);
  });

  testWidgets('tombol "Masuk dengan Google" → tampil Beranda', (tester) async {
    await tester.pumpWidget(buildApp(loggedIn: false));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk dengan Google'));
    await tester.pumpAndSettle();

    expect(find.text('Masuk dengan Google'), findsNothing);
    expect(find.text('Mei 2026'), findsOneWidget);
  });

  testWidgets('dashboard menampilkan saldo dan peringatan anggaran',
      (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Mei 2026'), findsOneWidget);
    // Saldo = 1.000.000 - 360.000
    expect(find.textContaining('640.000'), findsOneWidget);
    // Hiburan 160.000 > anggaran 100.000
    expect(find.textContaining('Melebihi anggaran'), findsOneWidget);
  });

  testWidgets('bisa pindah ke semua tab tanpa error', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    for (final tab in ['Transaksi', 'Anggaran', 'Pengaturan', 'Beranda']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('pindah tab beranimasi dan posisi scroll tetap tersimpan',
      (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    // Pembungkus animasi = FadeTransition/SlideTransition terdekat di atas
    // IndexedStack milik HomeShell.
    final stack = find.descendant(
      of: find.byType(HomeShell),
      matching: find.byType(IndexedStack),
    );
    double opacity() => tester
        .widget<FadeTransition>(
          find.ancestor(of: stack, matching: find.byType(FadeTransition)).first,
        )
        .opacity
        .value;
    double dx() => tester
        .widget<SlideTransition>(
          find.ancestor(of: stack, matching: find.byType(SlideTransition)).first,
        )
        .position
        .value
        .dx;
    ScrollPosition dashboardScroll() => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(DashboardPage, skipOffstage: false),
                matching: find.byType(Scrollable, skipOffstage: false),
                skipOffstage: false,
              )
              .first,
        )
        .position;

    expect(opacity(), 1);
    dashboardScroll().jumpTo(80);
    await tester.pump();

    // Ke tab di kanan: masuk dari kanan.
    await tester.tap(find.text('Transaksi').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(opacity(), inExclusiveRange(0, 1));
    expect(dx(), greaterThan(0));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    expect(dx(), 0);

    // Kembali ke tab di kiri: masuk dari kiri, scroll tidak hilang.
    await tester.tap(find.text('Beranda').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(dx(), lessThan(0));
    await tester.pumpAndSettle();
    expect(dashboardScroll().pixels, 80);
  });

  testWidgets('layar kecil (320x568) tidak overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    for (final tab in ['Transaksi', 'Anggaran', 'Pengaturan']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('TransactionDetailPage menerima object lewat constructor',
      (tester) async {
    final t = TransactionModel(
      id: 'x',
      amount: 25000,
      currency: 'IDR',
      amountIdr: 25000,
      categoryId: 'makan',
      type: TransactionType.expense,
      date: DateTime(2026, 5, 2),
      note: 'Nasi kuning',
      updatedAt: DateTime(2026, 5, 2),
    );
    await tester.pumpWidget(buildApp(
      child: MaterialApp(home: TransactionDetailPage(transaction: t)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Makan'), findsOneWidget);
    expect(find.text('Nasi kuning'), findsOneWidget);
  });
}

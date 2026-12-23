// Integration test KasKu: satu alur end-to-end di perangkat sungguhan.
//
// Jalankan dengan HP terhubung:
//   flutter devices                                   (lihat id perangkat)
//   flutter test integration_test/app_test.dart -d <id-perangkat>
//
// Aplikasi dibangun lewat AppProviders + repository in-memory (bukan main()),
// supaya test ini tidak bergantung pada Firebase/SQLite yang sedang dikerjakan.

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasku/app.dart';
import 'package:kasku/pages/home_shell.dart';
import 'package:kasku/services/in_memory_budget_repository.dart';
import 'package:kasku/services/in_memory_recurring_expense_repository.dart';
import 'package:kasku/services/in_memory_transaction_repository.dart';
import 'package:kasku/state/transaction_state.dart';
import 'package:kasku/utils/format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Angka saldo seperti yang tampil di kartu saldo Beranda ("563.000").
String balanceDigits(double value) =>
    formatRupiah(value.abs()).replaceFirst('Rp', '').trim();

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets(
    'tambah transaksi: muncul di tab Transaksi dan saldo Beranda berubah',
    (tester) async {
      const amount = 123456.0;
      const note = 'Beli buku (integration test)';

      // 1. Buka aplikasi dalam keadaan sudah login.
      await tester.pumpWidget(
        AppProviders(
          transactionRepository: InMemoryTransactionRepository.withSampleData(),
          budgetRepository: InMemoryBudgetRepository.withSampleData(),
          recurringExpenseRepository:
              InMemoryRecurringExpenseRepository.withSampleData(),
          startLoggedIn: true,
          // Tidak ada request jaringan sungguhan.
          httpClient: MockClient((_) async => http.Response('{}', 500)),
          child: const KasKuApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomeShell), findsOneWidget);
      final state =
          tester.element(find.byType(HomeShell)).read<TransactionState>();
      final balanceBefore = state.balance;
      final countBefore = state.items.length;
      expect(find.textContaining(balanceDigits(balanceBefore)), findsWidgets);

      // 2. Tekan tombol + di Beranda.
      await tester.tap(find.byTooltip('Tambah transaksi'));
      await tester.pumpAndSettle();
      expect(find.text('Simpan transaksi'), findsOneWidget);

      // 3. Isi nominal, pilih kategori, isi catatan, lalu simpan.
      await tester.enterText(find.byType(TextField).first, '123456');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Kuliah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kuliah'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(TextField).last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, note);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan transaksi'));
      await tester.pumpAndSettle();

      // Kembali ke Beranda, form sudah tertutup.
      expect(find.text('Simpan transaksi'), findsNothing);
      expect(find.text('Transaksi disimpan'), findsOneWidget);

      // 4a. Saldo berubah di state dan di kartu saldo Beranda.
      expect(state.items.length, countBefore + 1);
      expect(state.balance, balanceBefore - amount);
      expect(
        find.textContaining(balanceDigits(balanceBefore - amount)),
        findsWidgets,
      );

      // 4b. Transaksi muncul di tab Transaksi.
      await tester.tap(find.text('Transaksi').last);
      await tester.pumpAndSettle();
      expect(find.text(note), findsOneWidget);
      expect(find.textContaining('123.456'), findsWidgets);
    },
  );
}

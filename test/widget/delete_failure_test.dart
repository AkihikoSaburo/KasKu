import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasku/app.dart';
import 'package:kasku/pages/recurring_expense_form_page.dart';
import 'package:kasku/pages/transaction_detail_page.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_budget_repository.dart';
import '../helpers/fake_recurring_expense_repository.dart';
import '../helpers/fake_transaction_repository.dart';

class _FailingTransactionRepository extends FakeTransactionRepository {
  @override
  Future<void> delete(String id) async => throw Exception('disk penuh');
}

class _FailingRecurringRepository extends FakeRecurringExpenseRepository {
  @override
  Future<void> delete(String id) async => throw Exception('disk penuh');
}

/// Buka [page] di atas halaman kosong, tekan Hapus, lalu setujui dialognya.
Future<void> _openAndDelete(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(
    AppProviders(
      transactionRepository: _FailingTransactionRepository(),
      budgetRepository: FakeBudgetRepository(),
      recurringExpenseRepository: _FailingRecurringRepository(),
      httpClient: MockClient((_) async => http.Response('{}', 500)),
      startLoggedIn: true,
      initialMonth: DateTime(2026, 5),
      child: const MaterialApp(home: Scaffold()),
    ),
  );
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(MaterialPageRoute<void>(builder: (_) => page));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Hapus'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: find.byType(AlertDialog), matching: find.text('Hapus')),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('gagal hapus transaksi → pesan tampil, halaman tetap terbuka', (
    tester,
  ) async {
    final t = FakeTransactionRepository.sampleTransactions()[1];
    await _openAndDelete(tester, TransactionDetailPage(transaction: t));

    expect(find.textContaining('Gagal menghapus'), findsOneWidget);
    expect(find.text('Transaksi dihapus'), findsNothing);
    expect(find.byType(TransactionDetailPage), findsOneWidget);
  });

  testWidgets('gagal hapus tagihan → pesan tampil, form tetap terbuka', (
    tester,
  ) async {
    final e = FakeRecurringExpenseRepository.sampleExpenses().first;
    await _openAndDelete(tester, RecurringExpenseFormPage(initial: e));

    expect(find.textContaining('Gagal menghapus'), findsOneWidget);
    expect(find.byType(RecurringExpenseFormPage), findsOneWidget);
  });
}

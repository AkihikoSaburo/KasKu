import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'services/budget_repository.dart';
import 'services/in_memory_budget_repository.dart';
import 'services/in_memory_recurring_expense_repository.dart';
import 'services/in_memory_transaction_repository.dart';
import 'services/recurring_expense_repository.dart';
import 'services/transaction_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Nama bulan/hari dalam Bahasa Indonesia untuk DateFormat.
  await initializeDateFormatting('id_ID');
  Intl.defaultLocale = 'id_ID';

  // ===========================================================================
  // GANTI DI SINI saat penyimpanan permanen siap, mis.:
  //   final TransactionRepository transactionRepo =
  //       SqliteTransactionRepository(db);
  // UI dan state tidak perlu diubah.
  // ===========================================================================
  final TransactionRepository transactionRepo =
      InMemoryTransactionRepository.withSampleData();
  final BudgetRepository budgetRepo = InMemoryBudgetRepository.withSampleData();
  final RecurringExpenseRepository recurringRepo =
      InMemoryRecurringExpenseRepository.withSampleData();

  runApp(
    AppProviders(
      transactionRepository: transactionRepo,
      budgetRepository: budgetRepo,
      recurringExpenseRepository: recurringRepo,
      child: const KasKuApp(),
    ),
  );
}

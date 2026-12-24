import '../models/recurring_expense.dart';
import 'recurring_expense_repository.dart';

/// Implementasi berbasis `List` (hilang saat app ditutup). Dipakai integration
/// test; aplikasi memakai `SqliteRecurringExpenseRepository`.
class InMemoryRecurringExpenseRepository implements RecurringExpenseRepository {
  InMemoryRecurringExpenseRepository({
    List<RecurringExpense>? expenses,
    List<RecurringPayment>? payments,
  })  : _expenses = [...?expenses],
        _payments = [...?payments];

  /// Contoh tagihan anak kos. "Bayar kos" bulan ini sudah lunas lewat
  /// transaksi contoh `sample-kos` di [InMemoryTransactionRepository].
  factory InMemoryRecurringExpenseRepository.withSampleData() {
    final now = DateTime.now();
    return InMemoryRecurringExpenseRepository(
      expenses: const [
        RecurringExpense(
            id: 'rec-kos', name: 'Bayar kos', amount: 700000,
            categoryId: 'kos', dueDay: 5),
        RecurringExpense(
            id: 'rec-listrik', name: 'Token listrik', amount: 100000,
            categoryId: 'kos', dueDay: 10),
        RecurringExpense(
            id: 'rec-wifi', name: 'WiFi', amount: 150000,
            categoryId: 'kos', dueDay: 20),
      ],
      payments: [
        RecurringPayment(
          recurringId: 'rec-kos',
          year: now.year,
          month: now.month,
          transactionId: 'sample-kos',
        ),
      ],
    );
  }

  final List<RecurringExpense> _expenses;
  final List<RecurringPayment> _payments;

  @override
  Future<List<RecurringExpense>> getAll() async => List.of(_expenses);

  @override
  Future<void> upsert(RecurringExpense e) async {
    final i = _expenses.indexWhere((x) => x.id == e.id);
    if (i == -1) {
      _expenses.add(e);
    } else {
      _expenses[i] = e;
    }
  }

  @override
  Future<void> delete(String id) async {
    _expenses.removeWhere((x) => x.id == id);
    _payments.removeWhere((p) => p.recurringId == id);
  }

  @override
  Future<List<RecurringPayment>> getPaymentsByMonth(int year, int month) async =>
      _payments.where((p) => p.year == year && p.month == month).toList();

  @override
  Future<void> savePayment(RecurringPayment p) async {
    await deletePayment(p.recurringId, p.year, p.month);
    _payments.add(p);
  }

  @override
  Future<void> deletePayment(String recurringId, int year, int month) async {
    _payments.removeWhere((p) =>
        p.recurringId == recurringId && p.year == year && p.month == month);
  }
}

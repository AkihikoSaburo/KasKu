import 'package:kasku/models/recurring_expense.dart';
import 'package:kasku/services/recurring_expense_repository.dart';

/// Fake in-memory untuk test. Data dummy: kos (tgl 5), listrik (tgl 10),
/// WiFi (tgl 20), dan galon yang nonaktif. Belum ada pembayaran.
class FakeRecurringExpenseRepository implements RecurringExpenseRepository {
  FakeRecurringExpenseRepository({
    List<RecurringExpense>? expenses,
    List<RecurringPayment>? payments,
  })  : expenses = [...(expenses ?? sampleExpenses())],
        payments = [...?payments];

  final List<RecurringExpense> expenses;
  final List<RecurringPayment> payments;

  static List<RecurringExpense> sampleExpenses() => const [
        RecurringExpense(
            id: 'r-kos', name: 'Bayar kos', amount: 700000,
            categoryId: 'kos', dueDay: 5),
        RecurringExpense(
            id: 'r-listrik', name: 'Token listrik', amount: 100000,
            categoryId: 'kos', dueDay: 10),
        RecurringExpense(
            id: 'r-wifi', name: 'WiFi', amount: 150000,
            categoryId: 'kos', dueDay: 20),
        RecurringExpense(
            id: 'r-galon', name: 'Galon', amount: 20000,
            categoryId: 'kos', dueDay: 1, active: false),
      ];

  @override
  Future<List<RecurringExpense>> getAll() async => List.of(expenses);

  @override
  Future<void> upsert(RecurringExpense e) async {
    final i = expenses.indexWhere((x) => x.id == e.id);
    if (i == -1) {
      expenses.add(e);
    } else {
      expenses[i] = e;
    }
  }

  @override
  Future<void> delete(String id) async {
    expenses.removeWhere((x) => x.id == id);
    payments.removeWhere((p) => p.recurringId == id);
  }

  @override
  Future<List<RecurringPayment>> getPaymentsByMonth(int year, int month) async =>
      payments.where((p) => p.year == year && p.month == month).toList();

  @override
  Future<void> savePayment(RecurringPayment p) async {
    await deletePayment(p.recurringId, p.year, p.month);
    payments.add(p);
  }

  @override
  Future<void> deletePayment(String recurringId, int year, int month) async {
    payments.removeWhere((p) =>
        p.recurringId == recurringId && p.year == year && p.month == month);
  }
}

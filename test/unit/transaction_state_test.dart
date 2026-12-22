import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/state/budget_state.dart';
import 'package:kasku/state/transaction_state.dart';

import '../helpers/fake_budget_repository.dart';
import '../helpers/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository repo;
  late TransactionState state;

  setUp(() {
    repo = FakeTransactionRepository();
    state = TransactionState(repo, initialMonth: DateTime(2026, 5));
  });

  test('loadMonth hanya memuat transaksi bulan terpilih', () async {
    await state.loadMonth();
    expect(state.items.map((t) => t.id), unorderedEquals(['t1', 't2', 't3']));
    expect(state.isLoading, isFalse);
    expect(state.error, isNull);
  });

  test('item diurutkan dari tanggal terbaru', () async {
    await state.loadMonth();
    expect(state.items.first.id, 't3');
  });

  test('totalIncome, totalExpense, balance memakai amountIdr', () async {
    await state.loadMonth();
    expect(state.totalIncome, 1000000);
    expect(state.totalExpense, 200000 + 160000);
    expect(state.balance, 1000000 - 360000);
  });

  test('expenseByCategory menjumlahkan per kategori', () async {
    await state.loadMonth();
    expect(state.expenseByCategory, {'makan': 200000.0, 'hiburan': 160000.0});
  });

  test('previousMonth pindah ke April', () async {
    await state.loadMonth();
    await state.previousMonth();
    expect(state.selectedMonth, 4);
    expect(state.items.single.id, 't4');
  });

  test('nextMonth dari Desember pindah ke Januari tahun berikutnya', () async {
    await state.loadMonth(2026, 12);
    await state.nextMonth();
    expect(state.selectedYear, 2027);
    expect(state.selectedMonth, 1);
  });

  test('add, update, delete memperbarui list', () async {
    await state.loadMonth();
    final t = TransactionModel.create(
      amount: 50000,
      currency: 'IDR',
      amountIdr: 50000,
      categoryId: 'makan',
      type: TransactionType.expense,
      date: DateTime(2026, 5, 20),
    );
    await state.add(t);
    expect(state.findById(t.id), isNotNull);
    expect(state.expenseByCategory['makan'], 250000);

    await state.update(t.copyWith(amount: 75000, amountIdr: 75000));
    expect(state.findById(t.id)!.amountIdr, 75000);

    await state.delete(t.id);
    expect(state.findById(t.id), isNull);
  });

  test('error dari repository ditampilkan lewat state.error', () async {
    repo.shouldFail = true;
    await state.loadMonth();
    expect(state.error, isNotNull);
    expect(state.items, isEmpty);
  });

  test('notifyListeners dipanggil saat loadMonth', () async {
    var count = 0;
    state.addListener(() => count++);
    await state.loadMonth();
    expect(count, greaterThanOrEqualTo(2)); // mulai loading + selesai
  });

  group('BudgetState', () {
    test('isOverBudget mengikuti pengeluaran dari TransactionState', () async {
      final budgets = BudgetState(FakeBudgetRepository())..bindTo(state);
      await state.loadMonth();
      await budgets.loadMonth(2026, 5);

      // hiburan: 160.000 > batas 100.000
      expect(budgets.isOverBudget('hiburan'), isTrue);
      // makan: 200.000 <= batas 500.000
      expect(budgets.isOverBudget('makan'), isFalse);
      // transport: tidak punya anggaran
      expect(budgets.isOverBudget('transport'), isFalse);
      expect(budgets.overBudgetCategoryIds, ['hiburan']);
      budgets.dispose();
    });

    test('setLimit menambah anggaran baru', () async {
      final budgets = BudgetState(FakeBudgetRepository())..bindTo(state);
      await state.loadMonth();
      await budgets.loadMonth(2026, 5);
      await budgets.setLimit('transport', 10000);
      expect(budgets.budgetFor('transport')?.limit, 10000);
      budgets.dispose();
    });
  });
}

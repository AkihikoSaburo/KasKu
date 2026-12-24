import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/models/recurring_expense.dart';
import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/state/recurring_expense_state.dart';
import 'package:kasku/state/transaction_state.dart';

import '../helpers/fake_recurring_expense_repository.dart';
import '../helpers/fake_transaction_repository.dart';

/// Biarkan Future yang tidak di-await (mis. loadMonth dari listener) selesai.
Future<void> flush() => Future<void>.delayed(Duration.zero);

/// Permintaan bulan April ditahan sampai test menyelesaikannya.
class _SlowAprilRepository extends FakeRecurringExpenseRepository {
  final april = Completer<List<RecurringPayment>>();

  @override
  Future<List<RecurringPayment>> getPaymentsByMonth(int year, int month) =>
      month == 4 ? april.future : super.getPaymentsByMonth(year, month);
}

void main() {
  late FakeTransactionRepository txRepo;
  late FakeRecurringExpenseRepository recRepo;
  late TransactionState tx;
  late RecurringExpenseState state;

  setUp(() async {
    txRepo = FakeTransactionRepository();
    recRepo = FakeRecurringExpenseRepository();
    tx = TransactionState(txRepo, initialMonth: DateTime(2026, 5));
    // "Hari ini" = 8 Mei 2026.
    state = RecurringExpenseState(recRepo, clock: () => DateTime(2026, 5, 8))
      ..bindTo(tx);
    await tx.loadMonth();
    await state.loadMonth(2026, 5);
  });

  tearDown(() => state.dispose());

  RecurringExpense byId(String id) =>
      state.expenses.firstWhere((e) => e.id == id);

  test('status mengikuti tanggal jatuh tempo', () {
    expect(state.statusOf(byId('r-kos')), RecurringStatus.overdue); // tgl 5
    expect(state.statusOf(byId('r-listrik')), RecurringStatus.dueSoon); // tgl 10
    expect(state.statusOf(byId('r-wifi')), RecurringStatus.upcoming); // tgl 20
    expect(state.overdue.map((e) => e.id), ['r-kos']);
  });

  test('tagihan nonaktif tidak dihitung', () {
    expect(state.activeExpenses.length, 3);
    expect(state.totalMonthly, 950000);
    expect(state.totalUnpaid, 950000);
    // Nonaktif tetap tampil, tapi di urutan paling bawah.
    expect(state.expenses.last.id, 'r-galon');
  });

  test('pay membuat transaksi pengeluaran dan menandai lunas', () async {
    final t = await state.pay(byId('r-kos'), amount: 750000);

    expect(t.type, TransactionType.expense);
    expect(t.categoryId, 'kos');
    expect(t.amountIdr, 750000);
    expect(t.note, 'Bayar kos');
    expect(t.date, DateTime(2026, 5, 8)); // bulan berjalan → hari ini
    expect(tx.findById(t.id), isNotNull);

    expect(state.isPaid('r-kos'), isTrue);
    expect(state.statusOf(byId('r-kos')), RecurringStatus.paid);
    expect(state.paidCount, 1);
    expect(state.totalPaid, 750000);
    expect(state.totalUnpaid, 250000);
    expect(recRepo.payments.single.transactionId, t.id);
  });

  test('menghapus transaksi pembayaran membuat tagihan belum lunas lagi',
      () async {
    final t = await state.pay(byId('r-kos'));
    await tx.delete(t.id);
    expect(state.isPaid('r-kos'), isFalse);
  });

  test('cancelPayment menghapus catatan dan transaksinya', () async {
    final t = await state.pay(byId('r-listrik'));
    await state.cancelPayment(byId('r-listrik'));
    expect(state.isPaid('r-listrik'), isFalse);
    expect(tx.findById(t.id), isNull);
    expect(recRepo.payments, isEmpty);
  });

  test('pindah bulan: status lunas dihitung per bulan', () async {
    await state.pay(byId('r-kos'));
    await tx.nextMonth(); // Juni 2026
    await flush();
    expect(state.selectedMonth, 6);
    expect(state.isPaid('r-kos'), isFalse);
    // Juni belum datang → semua masih "belum dibayar" biasa.
    expect(state.statusOf(byId('r-kos')), RecurringStatus.upcoming);

    await tx.previousMonth();
    await flush();
    expect(state.isPaid('r-kos'), isTrue);
  });

  test('pembayaran bulan lain memakai tanggal jatuh tempo bulan itu', () async {
    await tx.nextMonth();
    await flush();
    expect(state.defaultPayDate(byId('r-wifi')), DateTime(2026, 6, 20));
  });

  test('upsert dan delete tagihan', () async {
    await state.upsert(const RecurringExpense(
        id: 'r-laundry', name: 'Laundry', amount: 50000,
        categoryId: 'lainnya', dueDay: 15));
    expect(state.expenses.any((e) => e.id == 'r-laundry'), isTrue);

    await state.delete('r-laundry');
    expect(state.expenses.any((e) => e.id == 'r-laundry'), isFalse);
  });

  test('RecurringExpense toMap menyimpan active sebagai 0/1', () {
    final e = byId('r-galon');
    expect(e.toMap()['active'], 0);
    expect(RecurringExpense.fromMap(e.toMap()), e);
    expect(RecurringExpense.fromJson(e.toJson()), e);
  });

  test('bulan lama yang gagal belakangan tidak mengosongkan bulan aktif',
      () async {
    final repo = _SlowAprilRepository();
    final slow = RecurringExpenseState(repo);
    addTearDown(slow.dispose);

    final april = slow.loadMonth(2026, 4);
    await slow.loadMonth(2026, 5);
    expect(slow.expenses, hasLength(4));

    repo.april.completeError(Exception('gagal'));
    await april;

    expect(slow.expenses, hasLength(4));
    expect(slow.error, isNull);
  });
}

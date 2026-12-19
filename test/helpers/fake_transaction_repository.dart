import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/services/transaction_repository.dart';

/// Fake in-memory untuk test. Datanya tetap (tanggal pasti), jadi hasil test
/// tidak bergantung pada tanggal hari ini.
///
/// Set [shouldFail] = true untuk mensimulasikan error penyimpanan.
class FakeTransactionRepository implements TransactionRepository {
  FakeTransactionRepository([List<TransactionModel>? initial])
      : items = [...(initial ?? sampleTransactions())];

  final List<TransactionModel> items;
  bool shouldFail = false;
  int getByMonthCalls = 0;

  /// Data dummy: Mei 2026 (3 transaksi) dan April 2026 (1 transaksi).
  static List<TransactionModel> sampleTransactions() {
    final updated = DateTime(2026, 5, 1);
    return [
      TransactionModel(
        id: 't1',
        amount: 1000000,
        currency: 'IDR',
        amountIdr: 1000000,
        categoryId: 'kiriman',
        type: TransactionType.income,
        date: DateTime(2026, 5, 1),
        updatedAt: updated,
      ),
      TransactionModel(
        id: 't2',
        amount: 200000,
        currency: 'IDR',
        amountIdr: 200000,
        categoryId: 'makan',
        type: TransactionType.expense,
        date: DateTime(2026, 5, 3),
        updatedAt: updated,
      ),
      TransactionModel(
        id: 't3',
        amount: 10,
        currency: 'USD',
        amountIdr: 160000,
        categoryId: 'hiburan',
        type: TransactionType.expense,
        date: DateTime(2026, 5, 10),
        note: 'Langganan',
        updatedAt: updated,
      ),
      TransactionModel(
        id: 't4',
        amount: 50000,
        currency: 'IDR',
        amountIdr: 50000,
        categoryId: 'transport',
        type: TransactionType.expense,
        date: DateTime(2026, 4, 20),
        updatedAt: updated,
      ),
    ];
  }

  void _maybeFail() {
    if (shouldFail) throw Exception('Fake repository error');
  }

  @override
  Future<List<TransactionModel>> getByMonth(int year, int month) async {
    getByMonthCalls++;
    _maybeFail();
    return items
        .where((t) => t.date.year == year && t.date.month == month)
        .toList();
  }

  @override
  Future<void> add(TransactionModel t) async {
    _maybeFail();
    items.add(t);
  }

  @override
  Future<void> update(TransactionModel t) async {
    _maybeFail();
    final i = items.indexWhere((e) => e.id == t.id);
    if (i != -1) items[i] = t;
  }

  @override
  Future<void> delete(String id) async {
    _maybeFail();
    items.removeWhere((e) => e.id == id);
  }
}

import '../models/transaction_model.dart';
import 'syncable_transaction_repository.dart';

/// Implementasi berbasis `List` (hilang saat app ditutup). Dipakai integration
/// test dan harness; aplikasi memakai `SqliteTransactionRepository`.
class InMemoryTransactionRepository implements SyncableTransactionRepository {
  InMemoryTransactionRepository([List<TransactionModel>? initial])
      : _items = [...?initial];

  /// Repository dengan beberapa transaksi contoh di bulan berjalan dan bulan
  /// lalu, supaya dashboard dan filter bulan langsung terlihat isinya.
  factory InMemoryTransactionRepository.withSampleData() {
    final now = DateTime.now();
    DateTime day(int d, {int monthOffset = 0}) =>
        DateTime(now.year, now.month + monthOffset, d);
    TransactionModel tx(
      double amount,
      String categoryId,
      TransactionType type,
      DateTime date, {
      String currency = 'IDR',
      double? amountIdr,
      String? note,
    }) =>
        TransactionModel.create(
          amount: amount,
          currency: currency,
          amountIdr: amountIdr ?? amount,
          categoryId: categoryId,
          type: type,
          date: date,
          note: note,
        );

    return InMemoryTransactionRepository([
      tx(1500000, 'kiriman', TransactionType.income, day(1),
          note: 'Kiriman orang tua'),
      // id tetap supaya cocok dengan contoh pengeluaran wajib "Bayar kos".
      tx(700000, 'kos', TransactionType.expense, day(2), note: 'Bayar kos')
          .copyWith(id: 'sample-kos'),
      tx(45000, 'makan', TransactionType.expense, day(3)),
      tx(30000, 'transport', TransactionType.expense, day(4)),
      tx(10, 'hiburan', TransactionType.expense, day(5),
          currency: 'USD', amountIdr: 162000, note: 'Langganan streaming'),
      tx(1200000, 'kiriman', TransactionType.income, day(1, monthOffset: -1)),
      tx(650000, 'makan', TransactionType.expense, day(15, monthOffset: -1)),
    ]);
  }

  final List<TransactionModel> _items;

  @override
  Future<List<TransactionModel>> getByMonth(int year, int month) async {
    return _items
        .where((t) => t.date.year == year && t.date.month == month)
        .toList();
  }

  @override
  Future<void> add(TransactionModel t) async {
    _items.add(t);
  }

  @override
  Future<void> update(TransactionModel t) async {
    final i = _items.indexWhere((e) => e.id == t.id);
    if (i == -1) throw StateError('Transaksi ${t.id} tidak ditemukan');
    _items[i] = t;
  }

  @override
  Future<void> delete(String id) async {
    _items.removeWhere((e) => e.id == id);
  }

  @override
  Future<List<TransactionModel>> getDrafts() async =>
      _items.where((t) => t.syncStatus == SyncStatus.draft).toList()
        ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));

  @override
  Future<void> markSynced(String id, {required DateTime updatedAt}) async {
    final i = _items.indexWhere((e) => e.id == id && e.updatedAt == updatedAt);
    if (i != -1) _items[i] = _items[i].copyWith(syncStatus: SyncStatus.synced);
  }

  @override
  Future<int> restore(Future<List<TransactionModel>> Function() fetch) async {
    var changed = 0;
    for (final t in await fetch()) {
      final synced = t.copyWith(syncStatus: SyncStatus.synced);
      final i = _items.indexWhere((e) => e.id == t.id);
      if (i == -1) {
        _items.add(synced);
        changed++;
      } else if (_items[i].syncStatus == SyncStatus.synced &&
          t.updatedAt.isAfter(_items[i].updatedAt)) {
        _items[i] = synced;
        changed++;
      }
    }
    return changed;
  }
}

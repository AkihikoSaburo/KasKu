import '../models/transaction_model.dart';

/// Kontrak penyimpanan transaksi.
///
/// UI dan state hanya mengenal interface ini, sehingga implementasinya bisa
/// diganti (in-memory → SQLite → Firestore) cukup di `main.dart`.
abstract class TransactionRepository {
  Future<List<TransactionModel>> getByMonth(int year, int month);
  Future<void> add(TransactionModel t);
  Future<void> update(TransactionModel t);
  Future<void> delete(String id);
}

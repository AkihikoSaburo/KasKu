import '../models/transaction_model.dart';

/// Kontrak penyimpanan cloud untuk SATU pengguna ([uid]): transaksi, serta
/// dokumen lain (kategori, anggaran, tagihan, catatan bayar) per koleksi.
///
/// `FirestoreTransactionService` (Firestore `users/{uid}/transactions/{id}`)
/// dipakai aplikasi; test memakai fake in-memory, jadi tidak butuh plugin
/// native Firebase.
abstract class CloudTransactionService {
  /// Pemilik data (uid Firebase Auth).
  String get uid;

  /// Simpan atau timpa transaksi (`id` = UUID dari HP, jadi aman diulang).
  /// Future selesai setelah server menerima data.
  Future<void> upsert(TransactionModel t);

  Future<void> delete(String id);

  /// Ambil semua transaksi milik [uid] langsung dari server (bukan cache).
  /// Melempar error kalau server tidak bisa dihubungi, supaya cache kosong
  /// tidak dikira "tidak ada data".
  Future<List<TransactionModel>> fetchAll();

  /// Semua transaksi milik [uid], ter-update realtime.
  Stream<List<TransactionModel>> watchAll();

  /// Simpan atau timpa `users/{uid}/{collection}/{id}`.
  Future<void> setDocument(
      String collection, String id, Map<String, dynamic> data);

  Future<void> deleteDocument(String collection, String id);

  /// Semua dokumen satu koleksi, langsung dari server seperti [fetchAll].
  Future<List<Map<String, dynamic>>> fetchDocuments(String collection);
}

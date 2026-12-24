import '../models/transaction_model.dart';
import 'transaction_repository.dart';

/// [TransactionRepository] yang mencatat status sinkron, untuk sinkronisasi
/// offline ke Firestore (F3).
///
/// Transaksi baru dan transaksi yang diedit tersimpan sebagai
/// [SyncStatus.draft] (`TransactionModel.create` dan
/// `TransactionState.updateTransaction` sudah mengaturnya). `SyncService`
/// mengirim semua draft ke Firestore, lalu memanggil [markSynced] untuk
/// setiap transaksi yang sudah diterima server.
abstract class SyncableTransactionRepository implements TransactionRepository {
  /// Semua transaksi berstatus draft (belum terkirim), terlama dulu
  /// berdasarkan `updatedAt`.
  Future<List<TransactionModel>> getDrafts();

  /// Tandai transaksi [id] sudah tersinkron.
  ///
  /// [updatedAt] = nilai `updatedAt` transaksi yang dikirim. Kalau transaksi
  /// sudah diedit lagi setelah dikirim (`updatedAt` di database lebih baru),
  /// statusnya tetap draft supaya editan terbaru ikut dikirim berikutnya.
  Future<void> markSynced(String id, {required DateTime updatedAt});

  /// Pulihkan transaksi dari cloud (mis. setelah aplikasi dipasang ulang).
  /// Mengembalikan jumlah transaksi yang ditambah atau diperbarui.
  ///
  /// - Belum ada di HP → ditambahkan sebagai synced.
  /// - Ada, sudah synced, dan versi cloud lebih baru → diperbarui.
  /// - Masih draft di HP → dibiarkan, karena editan di HP belum terkirim.
  /// - Ada di HP tapi tidak ada di cloud → dibiarkan, tidak dihapus.
  ///
  /// Berupa fungsi [fetch], bukan daftar jadi: tujuan penyimpanan ditentukan
  /// SEBELUM mengunduh, jadi kalau akun berganti di tengah jalan, data tidak
  /// masuk ke database akun lain.
  Future<int> restore(Future<List<TransactionModel>> Function() fetch);
}

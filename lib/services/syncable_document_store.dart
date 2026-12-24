import 'package:flutter/foundation.dart';

/// Perubahan yang belum terkirim ke cloud.
class PendingDocument {
  const PendingDocument({required this.collection, required this.id, this.data});

  /// Nama subkoleksi di `users/{uid}/...`, mis. `budgets`.
  final String collection;
  final String id;

  /// Isi dokumen; null = sudah dihapus di HP, jadi hapus juga di cloud.
  final Map<String, dynamic>? data;
}

/// Penyimpanan lokal anggaran, tagihan, dan kategori yang ikut disinkronkan.
///
/// Transaksi punya `syncStatus` sendiri (`SyncableTransactionRepository`).
/// Yang lain memakai antrean: setiap perubahan mencatat dokumen
/// mana yang berubah, lalu antrean itu dikirim saat online.
///
/// [push] dan [restore] menerima fungsi, bukan daftar: database akun dipilih
/// satu kali di awal, jadi aman kalau akun berganti di tengah jalan.
abstract class SyncableDocumentStore {
  /// Dipanggil setelah ada perubahan baru di antrean.
  VoidCallback? onChanged;

  /// Kirim isi antrean lewat [send]. Yang gagal tetap di antrean.
  Future<({int sent, int failed})> push(
    Future<void> Function(PendingDocument doc) send,
  );

  /// Gabungkan data cloud ke HP. [fetch] mengambil semua dokumen satu
  /// koleksi. Dokumen yang masih di antrean tidak ditimpa, dan yang tidak ada
  /// di cloud tidak dihapus. Mengembalikan jumlah yang berubah.
  Future<int> restore(
    Future<List<Map<String, dynamic>>> Function(String collection) fetch,
  );
}

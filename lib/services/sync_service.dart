import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/transaction_model.dart';
import '../state/transaction_state.dart';
import 'cloud_transaction_service.dart';
import 'syncable_document_store.dart';
import 'syncable_transaction_repository.dart';

/// Hasil satu putaran sinkronisasi.
class SyncResult {
  const SyncResult({
    this.sent = 0,
    this.failed = 0,
    this.queued = false,
    this.restored = 0,
    this.restoreFailed = false,
  });

  /// Jumlah data (transaksi dan dokumen lain) yang sudah diterima server.
  final int sent;

  /// Jumlah data yang gagal dikirim (dicoba lagi nanti).
  final int failed;

  /// Putaran lain masih berjalan, jadi permintaan ini dijalankan setelahnya.
  final bool queued;

  /// Jumlah data yang dipulihkan dari cloud ke HP.
  final int restored;

  /// Mengambil data dari cloud gagal (dicoba lagi otomatis).
  final bool restoreFailed;
}

/// Mengirim transaksi berstatus draft (SQLite) ke cloud (Firestore).
///
/// Alur per transaksi: `upsert` ke cloud → tunggu server menerima → baru
/// `markSynced`. Kalau satu gagal, yang lain tetap dikirim.
class SyncService {
  SyncService({
    required this.repository,
    required this.cloud,
    this.documents,
    this.timeout = const Duration(seconds: 15),
  });

  final SyncableTransactionRepository repository;
  final CloudTransactionService cloud;

  /// Anggaran, tagihan, dan kategori; null = hanya transaksi yang
  /// disinkronkan.
  final SyncableDocumentStore? documents;

  /// Batas tunggu per transaksi. Saat offline, Future `set()` Firestore
  /// tidak selesai sampai online lagi; tanpa batas ini sinkronisasi macet.
  /// Kalau timeout, transaksi tetap draft dan dikirim ulang di putaran
  /// berikutnya (aman karena `set()` dengan id yang sama idempoten).
  final Duration timeout;

  bool _running = false;

  /// Kirim semua draft. Kalau putaran sebelumnya masih berjalan, langsung
  /// kembali tanpa mengirim apa pun.
  Future<SyncResult> syncDrafts() async {
    if (_running) return const SyncResult();
    _running = true;
    try {
      final drafts = await repository.getDrafts();
      var sent = 0;
      var failed = 0;
      for (final t in drafts) {
        try {
          await cloud
              .upsert(t.copyWith(syncStatus: SyncStatus.synced))
              .timeout(timeout);
          // Kirim updatedAt yang dikirim: kalau transaksi diedit lagi selama
          // pengiriman, repository membiarkannya tetap draft.
          await repository.markSynced(t.id, updatedAt: t.updatedAt);
          sent++;
        } catch (e) {
          debugPrint('Sinkron transaksi ${t.id} gagal, dicoba lagi nanti: $e');
          failed++;
        }
      }
      return SyncResult(sent: sent, failed: failed);
    } finally {
      _running = false;
    }
  }

  /// Ambil semua transaksi akun ini dari cloud ke HP. Melempar error kalau
  /// server tidak bisa dihubungi. Mengembalikan jumlah yang dipulihkan.
  Future<int> restore() =>
      repository.restore(() => cloud.fetchAll().timeout(timeout));

  /// Kirim perubahan anggaran, tagihan, dan kategori, termasuk yang dihapus.
  Future<({int sent, int failed})> pushDocuments() async {
    final store = documents;
    if (store == null) return (sent: 0, failed: 0);
    return store.push((doc) {
      final data = doc.data;
      return (data == null
              ? cloud.deleteDocument(doc.collection, doc.id)
              : cloud.setDocument(doc.collection, doc.id, data))
          .timeout(timeout);
    });
  }

  /// Seperti [restore], untuk anggaran, tagihan, dan kategori.
  Future<int> restoreDocuments() async =>
      await documents?.restore(
          (collection) => cloud.fetchDocuments(collection).timeout(timeout)) ??
      0;

  /// Hapus di cloud. Gagal (mis. offline) diabaikan: keterbatasan yang
  /// dicatat di laporan, hapus saat offline tidak disinkronkan.
  Future<void> deleteRemote(String id) async {
    try {
      await cloud.delete(id).timeout(timeout);
    } catch (e) {
      debugPrint('Hapus transaksi $id di cloud gagal: $e');
    }
  }
}

/// Pembungkus repository SQLite yang memberi tahu saat data lokal berubah.
///
/// Dipasang sekali di main.dart. `SyncController` mengisi [onChanged] dan
/// [onDeleted] setelah pengguna masuk, dan mengosongkannya saat keluar.
class SyncingTransactionRepository implements SyncableTransactionRepository {
  SyncingTransactionRepository(this._inner);

  final SyncableTransactionRepository _inner;

  /// Dipanggil setelah transaksi ditambah atau diedit (ada draft baru).
  VoidCallback? onChanged;

  /// Dipanggil setelah transaksi dihapus secara lokal.
  void Function(String id)? onDeleted;

  @override
  Future<List<TransactionModel>> getByMonth(int year, int month) =>
      _inner.getByMonth(year, month);

  @override
  Future<void> add(TransactionModel t) async {
    await _inner.add(t);
    onChanged?.call();
  }

  @override
  Future<void> update(TransactionModel t) async {
    await _inner.update(t);
    onChanged?.call();
  }

  @override
  Future<void> delete(String id) async {
    await _inner.delete(id);
    onDeleted?.call(id);
  }

  @override
  Future<List<TransactionModel>> getDrafts() => _inner.getDrafts();

  @override
  Future<void> markSynced(String id, {required DateTime updatedAt}) =>
      _inner.markSynced(id, updatedAt: updatedAt);

  // Tanpa onChanged: data dari cloud sudah tersinkron.
  @override
  Future<int> restore(Future<List<TransactionModel>> Function() fetch) =>
      _inner.restore(fetch);
}

/// Menentukan KAPAN sinkronisasi dijalankan:
/// 1. saat dimulai (aplikasi dibuka / setelah login),
/// 2. setelah transaksi, anggaran, tagihan, atau kategori berubah,
/// 3. saat koneksi internet kembali ([onlineChanges] memancarkan `true`),
/// 4. otomatis dengan jeda kalau putaran sebelumnya gagal ([retryDelay]).
///
/// Satu putaran = kirim perubahan, lalu (sekali per login) pulihkan data dari
/// cloud, supaya data mengikuti akun walaupun aplikasi dipasang ulang.
///
/// Setelah ada yang berubah, [TransactionState] dimuat ulang supaya daftar
/// transaksi dan "Status sinkron" ikut diperbarui.
class SyncController {
  SyncController({
    required this.service,
    required this.repository,
    required this.transactions,
    this.onlineChanges,
    this.debounce = const Duration(seconds: 1),
    this.retryDelay = const Duration(seconds: 30),
  }) : _nextRetry = retryDelay;

  final SyncService service;
  final SyncingTransactionRepository repository;
  final TransactionState transactions;
  final Stream<bool>? onlineChanges;

  /// Jeda sebelum sinkron, supaya beberapa perubahan beruntun cukup satu
  /// putaran.
  final Duration debounce;

  /// Jeda percobaan ulang setelah gagal. Digandakan setiap gagal lagi, paling
  /// lama [maxRetryDelay], supaya tidak boros baterai saat lama offline.
  final Duration retryDelay;
  static const Duration maxRetryDelay = Duration(minutes: 5);
  Duration _nextRetry;

  StreamSubscription<bool>? _onlineSub;
  Timer? _timer;
  bool _disposed = false;

  bool _running = false;

  /// Ada pemicu yang datang saat putaran lain masih berjalan.
  bool _syncAgain = false;

  /// Data cloud sudah berhasil dipulihkan sejak login/aplikasi dibuka.
  bool _restored = false;
  bool _documentsRestored = false;

  /// Anggaran/tagihan/kategori baru dipulihkan, jadi layarnya juga perlu
  /// dimuat ulang.
  bool _reloadAll = false;

  CloudTransactionService get cloud => service.cloud;

  void start() {
    repository.onChanged = schedule;
    service.documents?.onChanged = schedule;
    repository.onDeleted = (id) => unawaited(service.deleteRemote(id));
    _onlineSub = onlineChanges?.listen((online) {
      if (!online) return;
      _nextRetry = retryDelay;
      schedule();
    });
    schedule();
  }

  /// Jadwalkan sinkron setelah [debounce].
  void schedule() => _scheduleIn(debounce);

  void _scheduleIn(Duration delay) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(syncNow()));
  }

  /// Sinkron sekarang (juga dipakai tombol "Sinkronkan sekarang").
  ///
  /// Kalau putaran lain masih berjalan (saat offline bisa 15 detik per
  /// draft), pemicu ini dicatat dan satu putaran lagi dijadwalkan setelahnya.
  /// Tanpa itu, draft yang dibuat di tengah putaran tertinggal walaupun
  /// koneksi sudah kembali.
  Future<SyncResult> syncNow() async {
    if (_disposed) return const SyncResult();
    if (_running) {
      _syncAgain = true;
      return const SyncResult(queued: true);
    }
    _running = true;
    final SyncResult result;
    try {
      result = await _runOnce();
    } finally {
      _running = false;
    }
    if (_disposed) return result;

    if (_syncAgain) {
      _syncAgain = false;
      schedule();
    } else if (result.failed > 0 || result.restoreFailed) {
      _scheduleIn(_nextRetry);
      final doubled = _nextRetry * 2;
      _nextRetry = doubled < maxRetryDelay ? doubled : maxRetryDelay;
    } else {
      _nextRetry = retryDelay;
    }
    if (_reloadAll) {
      _reloadAll = false;
      await transactions.reloadAll();
    } else if (result.sent > 0 || result.restored > 0) {
      await transactions.loadMonth();
    }
    return result;
  }

  Future<SyncResult> _runOnce() async {
    var sent = 0, failed = 0, restored = 0;
    try {
      final drafts = await service.syncDrafts();
      final documents = await service.pushDocuments();
      sent = drafts.sent + documents.sent;
      failed = drafts.failed + documents.failed;
    } catch (e) {
      debugPrint('Sinkronisasi gagal: $e');
    }

    // Dipisah: kalau salah satu gagal, yang sudah berhasil tidak diunduh ulang.
    try {
      if (!_restored && !_disposed) {
        restored += await service.restore();
        _restored = true;
      }
      if (!_documentsRestored && !_disposed) {
        final count = await service.restoreDocuments();
        _documentsRestored = true;
        _reloadAll = count > 0;
        restored += count;
      }
    } catch (e) {
      debugPrint('Pulihkan data dari cloud gagal, dicoba lagi nanti: $e');
    }
    return SyncResult(
      sent: sent,
      failed: failed,
      restored: restored,
      restoreFailed: !_restored || !_documentsRestored,
    );
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _onlineSub?.cancel();
    if (repository.onChanged == schedule) repository.onChanged = null;
    final documents = service.documents;
    if (documents?.onChanged == schedule) documents?.onChanged = null;
    repository.onDeleted = null;
  }
}

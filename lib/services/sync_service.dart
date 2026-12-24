import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/transaction_model.dart';
import '../state/transaction_state.dart';
import 'cloud_transaction_service.dart';
import 'syncable_transaction_repository.dart';

/// Hasil satu putaran sinkronisasi.
class SyncResult {
  const SyncResult({this.sent = 0, this.failed = 0, this.queued = false});

  /// Jumlah draft yang sudah diterima server dan ditandai synced.
  final int sent;

  /// Jumlah draft yang gagal dikirim (tetap draft, dicoba lagi nanti).
  final int failed;

  /// Putaran lain masih berjalan, jadi permintaan ini dijalankan setelahnya.
  final bool queued;
}

/// Mengirim transaksi berstatus draft (SQLite) ke cloud (Firestore).
///
/// Alur per transaksi: `upsert` ke cloud → tunggu server menerima → baru
/// `markSynced`. Kalau satu gagal, yang lain tetap dikirim.
class SyncService {
  SyncService({
    required this.repository,
    required this.cloud,
    this.timeout = const Duration(seconds: 15),
  });

  final SyncableTransactionRepository repository;
  final CloudTransactionService cloud;

  /// Batas tunggu per transaksi. Saat offline, Future `set()` Firestore
  /// tidak selesai sampai online lagi; tanpa batas ini sinkronisasi macet.
  /// Kalau timeout, transaksi tetap draft dan dikirim ulang di putaran
  /// berikutnya (aman karena `set()` dengan id yang sama idempoten).
  final Duration timeout;

  bool _running = false;

  /// `true` selama satu putaran [syncDrafts] masih berjalan.
  bool get isRunning => _running;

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
}

/// Menentukan KAPAN sinkronisasi dijalankan:
/// 1. saat dimulai (aplikasi dibuka / setelah login),
/// 2. setelah transaksi ditambah/diedit (lewat [SyncingTransactionRepository]),
/// 3. saat koneksi internet kembali ([onlineChanges] memancarkan `true`).
///
/// Setelah ada yang terkirim, [TransactionState.loadMonth] dipanggil supaya
/// "Status sinkron" di Detail transaksi ikut berubah menjadi "Tersinkron".
class SyncController {
  SyncController({
    required this.service,
    required this.repository,
    required this.transactions,
    this.onlineChanges,
    this.debounce = const Duration(seconds: 1),
  });

  final SyncService service;
  final SyncingTransactionRepository repository;
  final TransactionState transactions;
  final Stream<bool>? onlineChanges;

  /// Jeda sebelum sinkron, supaya beberapa perubahan beruntun cukup satu
  /// putaran.
  final Duration debounce;

  StreamSubscription<bool>? _onlineSub;
  Timer? _timer;
  bool _disposed = false;

  /// Ada pemicu yang datang saat putaran lain masih berjalan.
  bool _syncAgain = false;

  CloudTransactionService get cloud => service.cloud;

  void start() {
    repository.onChanged = schedule;
    repository.onDeleted = (id) => unawaited(service.deleteRemote(id));
    _onlineSub = onlineChanges?.listen((online) {
      if (online) schedule();
    });
    schedule();
  }

  /// Jadwalkan sinkron setelah [debounce].
  void schedule() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(debounce, () => unawaited(syncNow()));
  }

  /// Sinkron sekarang (juga dipakai tombol "Sinkronkan sekarang").
  ///
  /// Kalau putaran lain masih berjalan (saat offline bisa 15 detik per
  /// draft), pemicu ini dicatat dan satu putaran lagi dijadwalkan setelahnya.
  /// Tanpa itu, draft yang dibuat di tengah putaran tertinggal walaupun
  /// koneksi sudah kembali.
  Future<SyncResult> syncNow() async {
    if (_disposed) return const SyncResult();
    if (service.isRunning) {
      _syncAgain = true;
      return const SyncResult(queued: true);
    }
    SyncResult result;
    try {
      result = await service.syncDrafts();
    } catch (e) {
      debugPrint('Sinkronisasi gagal: $e');
      return const SyncResult();
    } finally {
      if (_syncAgain) {
        _syncAgain = false;
        schedule();
      }
    }
    if (result.sent > 0 && !_disposed) await transactions.loadMonth();
    return result;
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _onlineSub?.cancel();
    if (repository.onChanged == schedule) repository.onChanged = null;
    repository.onDeleted = null;
  }
}

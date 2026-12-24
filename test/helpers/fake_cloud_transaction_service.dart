import 'dart:async';

import 'package:kasku/models/transaction_model.dart';
import 'package:kasku/services/cloud_transaction_service.dart';

/// Pengganti Firestore di memori, jadi test tidak butuh plugin native.
class FakeCloudTransactionService implements CloudTransactionService {
  /// Isi "server": id → transaksi.
  final Map<String, TransactionModel> docs = {};

  /// Urutan id yang dicoba dikirim, termasuk yang gagal.
  final List<String> upsertCalls = [];

  /// Transaksi yang ditolak server (mis. permission-denied).
  final Set<String> rejectedIds = {};

  /// Meniru Firestore saat offline: Future tidak error, tapi tidak selesai.
  bool offline = false;

  /// Kalau diisi, upsert menunggu ini dulu (pengiriman sedang berjalan).
  Completer<void>? gate;

  @override
  String get uid => 'uid-test';

  @override
  Future<void> upsert(TransactionModel t) async {
    upsertCalls.add(t.id);
    if (offline) await Completer<void>().future;
    await gate?.future;
    if (rejectedIds.contains(t.id)) throw Exception('permission-denied');
    docs[t.id] = t;
  }

  @override
  Future<void> delete(String id) async {
    if (offline) await Completer<void>().future;
    if (rejectedIds.contains(id)) throw Exception('permission-denied');
    docs.remove(id);
  }

  /// Berapa kali data diambil dari server, termasuk yang gagal.
  int fetchCalls = 0;

  @override
  Future<List<TransactionModel>> fetchAll() async {
    fetchCalls++;
    if (offline) await Completer<void>().future;
    await gate?.future;
    return docs.values.toList();
  }

  @override
  Stream<List<TransactionModel>> watchAll() =>
      Stream.value(docs.values.toList());

  /// Dokumen selain transaksi: koleksi → id → isi.
  final Map<String, Map<String, Map<String, dynamic>>> documents = {};

  Future<void> _reach(String id) async {
    if (offline) await Completer<void>().future;
    await gate?.future;
    if (rejectedIds.contains(id)) throw Exception('permission-denied');
  }

  @override
  Future<void> setDocument(
      String collection, String id, Map<String, dynamic> data) async {
    await _reach(id);
    (documents[collection] ??= {})[id] = data;
  }

  @override
  Future<void> deleteDocument(String collection, String id) async {
    await _reach(id);
    documents[collection]?.remove(id);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchDocuments(String collection) async {
    await _reach(collection);
    return [...?documents[collection]?.values];
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/transaction_model.dart';
import 'cloud_transaction_service.dart';

/// [CloudTransactionService] berbasis Cloud Firestore.
///
/// Struktur data: `users/{uid}/transactions/{transactionId}`, isi dokumen =
/// `TransactionModel.toJson()`. Security Rules (`firestore.rules`) hanya
/// mengizinkan pemilik `uid` membaca/menulis datanya sendiri.
class FirestoreTransactionService implements CloudTransactionService {
  FirestoreTransactionService(this._firestore, this.uid);

  final FirebaseFirestore _firestore;

  @override
  final String uid;

  CollectionReference<Map<String, dynamic>> _of(String collection) =>
      _firestore.collection('users').doc(uid).collection(collection);

  CollectionReference<Map<String, dynamic>> get _collection =>
      _of('transactions');

  @override
  Future<void> upsert(TransactionModel t) =>
      _collection.doc(t.id).set(t.toJson());

  @override
  Future<void> delete(String id) => _collection.doc(id).delete();

  @override
  Future<List<TransactionModel>> fetchAll() async {
    final snapshot =
        await _collection.get(const GetOptions(source: Source.server));
    return [for (final doc in snapshot.docs) ?_parse(doc.data())];
  }

  @override
  Stream<List<TransactionModel>> watchAll() => _collection.snapshots().map(
        (snapshot) => [
          for (final doc in snapshot.docs) ?_parse(doc.data()),
        ],
      );

  @override
  Future<void> setDocument(
          String collection, String id, Map<String, dynamic> data) =>
      _of(collection).doc(id).set(data);

  @override
  Future<void> deleteDocument(String collection, String id) =>
      _of(collection).doc(id).delete();

  @override
  Future<List<Map<String, dynamic>>> fetchDocuments(String collection) async {
    final snapshot = await _of(collection)
        .get(const GetOptions(source: Source.server));
    return [for (final doc in snapshot.docs) doc.data()];
  }

  /// Dokumen yang formatnya tidak sesuai dilewati, tidak membuat stream error.
  static TransactionModel? _parse(Map<String, dynamic> data) {
    try {
      return TransactionModel.fromJson(data);
    } catch (e) {
      debugPrint('Dokumen transaksi tidak valid dilewati: $e');
      return null;
    }
  }
}

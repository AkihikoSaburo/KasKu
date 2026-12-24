import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/transaction_model.dart';
import '../services/transaction_repository.dart';
import 'auth_state.dart';

/// State daftar transaksi untuk bulan yang sedang dipilih.
///
/// Repository diterima lewat constructor (dependency injection), jadi state
/// ini tidak tahu apakah datanya dari memori, SQLite, atau Firestore.
class TransactionState extends ChangeNotifier {
  TransactionState(this._repo, {DateTime? initialMonth}) {
    final m = initialMonth ?? DateTime.now();
    _year = m.year;
    _month = m.month;
  }

  final TransactionRepository _repo;

  List<TransactionModel> _items = [];
  late int _year;
  late int _month;
  bool _isLoading = false;
  String? _error;

  /// Penanda request terakhir, supaya hasil `loadMonth` yang lama (mis. user
  /// menekan "bulan berikutnya" berkali-kali dengan cepat) tidak menimpa hasil
  /// yang baru.
  int _loadToken = 0;

  AuthState? _auth;
  String? _uid;
  int _accountVersion = 0;

  /// Bertambah setiap kali akun berganti atau data dipulihkan dari cloud.
  /// `BudgetState`, `RecurringExpenseState`, dan `CategoryState` memakainya
  /// untuk ikut memuat ulang.
  int get accountVersion => _accountVersion;

  UnmodifiableListView<TransactionModel> get items =>
      UnmodifiableListView(_items);
  int get selectedYear => _year;
  int get selectedMonth => _month;
  DateTime get selectedMonthDate => DateTime(_year, _month);
  bool get isLoading => _isLoading;
  String? get error => _error;

  double get totalIncome => _items
      .where((t) => t.isIncome)
      .fold(0.0, (sum, t) => sum + t.amountIdr);

  double get totalExpense => _items
      .where((t) => t.isExpense)
      .fold(0.0, (sum, t) => sum + t.amountIdr);

  double get balance => totalIncome - totalExpense;

  /// Total pengeluaran (IDR) per `categoryId` di bulan terpilih.
  Map<String, double> get expenseByCategory {
    final result = <String, double>{};
    for (final t in _items.where((t) => t.isExpense)) {
      result[t.categoryId] = (result[t.categoryId] ?? 0) + t.amountIdr;
    }
    return result;
  }

  TransactionModel? findById(String id) {
    for (final t in _items) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Ikuti akun yang sedang masuk: begitu `uid` berganti, transaksi akun
  /// sebelumnya langsung dibuang dari memori lalu data akun baru dimuat.
  void bindTo(AuthState auth) {
    _auth?.removeListener(_onAuthChanged);
    _auth = auth..addListener(_onAuthChanged);
    _uid = auth.uid;
  }

  void _onAuthChanged() {
    final uid = _auth?.uid;
    if (uid == _uid) return;
    _uid = uid;
    _items = [];
    reloadAll();
  }

  /// Muat ulang transaksi, dan lewat [accountVersion] juga anggaran, tagihan,
  /// dan kategori.
  Future<void> reloadAll() {
    _accountVersion++;
    return loadMonth();
  }

  /// Muat transaksi untuk [year]/[month]. Tanpa argumen = muat ulang bulan
  /// yang sedang dipilih.
  Future<void> loadMonth([int? year, int? month]) async {
    _year = year ?? _year;
    _month = month ?? _month;
    final token = ++_loadToken;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _repo.getByMonth(_year, _month);
      if (token != _loadToken) return; // sudah ada request yang lebih baru
      result.sort((a, b) => b.date.compareTo(a.date));
      _items = result;
    } catch (e) {
      if (token != _loadToken) return;
      _items = [];
      _error = 'Gagal memuat transaksi: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> nextMonth() {
    final d = DateTime(_year, _month + 1);
    return loadMonth(d.year, d.month);
  }

  Future<void> previousMonth() {
    final d = DateTime(_year, _month - 1);
    return loadMonth(d.year, d.month);
  }

  /// Simpan transaksi baru lalu muat ulang bulan terpilih.
  /// Error dilempar ulang supaya UI bisa menampilkan SnackBar.
  Future<void> add(TransactionModel t) async {
    await _repo.add(t);
    await loadMonth();
  }

  Future<void> update(TransactionModel t) async {
    await _repo.update(
        t.copyWith(updatedAt: DateTime.now(), syncStatus: SyncStatus.draft));
    await loadMonth();
  }

  /// Item langsung dibuang dari list (optimistic) supaya `Dismissible` tidak
  /// error karena item yang sudah digeser masih ada di tree. Jika gagal,
  /// data dimuat ulang dan error dilempar ke UI.
  Future<void> delete(String id) async {
    _items = _items.where((t) => t.id != id).toList();
    notifyListeners();
    try {
      await _repo.delete(id);
    } catch (_) {
      await loadMonth();
      rethrow;
    }
    await loadMonth();
  }

  @override
  void dispose() {
    _auth?.removeListener(_onAuthChanged);
    super.dispose();
  }
}

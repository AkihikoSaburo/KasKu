import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/budget.dart';
import '../services/budget_repository.dart';
import 'transaction_state.dart';

/// State anggaran bulan terpilih + pengecekan over-budget.
///
/// Data pengeluaran per kategori diambil dari [TransactionState] lewat
/// [bindTo], jadi kedua state selalu menunjuk ke bulan yang sama.
class BudgetState extends ChangeNotifier {
  BudgetState(this._repo);

  static int _idCounter = 0;

  final BudgetRepository _repo;

  List<Budget> _budgets = [];
  Map<String, double> _spent = {};
  int? _year;
  int? _month;
  int _accountVersion = 0;
  bool _isLoading = false;
  String? _error;

  TransactionState? _tx;
  VoidCallback? _txListener;

  UnmodifiableListView<Budget> get budgets => UnmodifiableListView(_budgets);
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Hubungkan dengan [TransactionState]: setiap kali transaksi berubah,
  /// pengeluaran per kategori di-update; kalau bulannya pindah, anggaran
  /// bulan itu dimuat.
  void bindTo(TransactionState tx) {
    unbind();
    _tx = tx;
    _txListener = () => _syncWith(tx);
    tx.addListener(_txListener!);
    _syncWith(tx);
  }

  void unbind() {
    if (_tx != null && _txListener != null) {
      _tx!.removeListener(_txListener!);
    }
    _tx = null;
    _txListener = null;
  }

  void _syncWith(TransactionState tx) {
    if (tx.accountVersion != _accountVersion) {
      // Akun berganti: jangan tampilkan anggaran akun sebelumnya.
      _accountVersion = tx.accountVersion;
      _budgets = [];
      loadMonth(tx.selectedYear, tx.selectedMonth);
    } else if (tx.selectedYear != _year || tx.selectedMonth != _month) {
      loadMonth(tx.selectedYear, tx.selectedMonth);
    }
    updateSpending(tx.expenseByCategory);
  }

  /// Ganti data pengeluaran per kategori (IDR).
  void updateSpending(Map<String, double> spent) {
    if (mapEquals(spent, _spent)) return;
    _spent = Map.of(spent);
    notifyListeners();
  }

  Future<void> loadMonth(int year, int month) async {
    _year = year;
    _month = month;
    final account = _accountVersion;
    // Sudah pindah bulan atau akun: hasil (atau error) ini tidak dipakai lagi.
    bool isStale() =>
        year != _year || month != _month || account != _accountVersion;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _repo.getByMonth(year, month);
      if (isStale()) return;
      _budgets = result;
    } catch (e) {
      if (isStale()) return;
      _budgets = [];
      _error = 'Gagal memuat anggaran: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Budget? budgetFor(String categoryId) {
    for (final b in _budgets) {
      if (b.categoryId == categoryId) return b;
    }
    return null;
  }

  double spentFor(String categoryId) => _spent[categoryId] ?? 0;

  /// true jika kategori punya anggaran dan pengeluarannya melebihi batas.
  bool isOverBudget(String categoryId) {
    final b = budgetFor(categoryId);
    if (b == null || b.limit <= 0) return false;
    return spentFor(categoryId) > b.limit;
  }

  /// Rasio pemakaian anggaran (0.0 – ∞). 0 jika tidak ada anggaran.
  double usageRatio(String categoryId) {
    final b = budgetFor(categoryId);
    if (b == null || b.limit <= 0) return 0;
    return spentFor(categoryId) / b.limit;
  }

  List<String> get overBudgetCategoryIds => _budgets
      .map((b) => b.categoryId)
      .where(isOverBudget)
      .toList(growable: false);

  /// Atur batas anggaran kategori untuk bulan terpilih (tambah atau ubah).
  Future<void> setLimit(String categoryId, double limit) async {
    final year = _year ?? DateTime.now().year;
    final month = _month ?? DateTime.now().month;
    final existing = budgetFor(categoryId);
    final budget = existing?.copyWith(limit: limit) ??
        Budget(
          id: '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}',
          categoryId: categoryId,
          year: year,
          month: month,
          limit: limit,
        );
    await _repo.upsert(budget);
    await loadMonth(year, month);
  }

  Future<void> removeLimit(String categoryId) async {
    final existing = budgetFor(categoryId);
    if (existing == null) return;
    await _repo.delete(existing.id);
    await loadMonth(existing.year, existing.month);
  }

  @override
  void dispose() {
    unbind();
    super.dispose();
  }
}

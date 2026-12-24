import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/recurring_expense.dart';
import '../models/transaction_model.dart';
import '../services/recurring_expense_repository.dart';
import 'transaction_state.dart';

/// Status satu tagihan wajib pada bulan terpilih.
enum RecurringStatus {
  /// Sudah dibayar bulan ini.
  paid,

  /// Belum dibayar, jatuh tempo masih lebih dari 3 hari lagi.
  upcoming,

  /// Belum dibayar, jatuh tempo ≤ 3 hari lagi (atau hari ini).
  dueSoon,

  /// Belum dibayar dan sudah lewat jatuh tempo.
  overdue,
}

/// State pengeluaran wajib (kos, listrik, WiFi, ...) untuk bulan terpilih.
///
/// Mengikuti bulan dari [TransactionState] lewat [bindTo], dan "membayar"
/// tagihan = menambah transaksi pengeluaran lewat [TransactionState] lalu
/// mencatat [RecurringPayment]. Jika transaksi pembayarannya dihapus, tagihan
/// otomatis kembali berstatus belum dibayar.
class RecurringExpenseState extends ChangeNotifier {
  RecurringExpenseState(this._repo, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final RecurringExpenseRepository _repo;

  /// Bisa diganti di test supaya "hari ini" tetap.
  final DateTime Function() _clock;

  List<RecurringExpense> _expenses = [];

  /// recurringId → transactionId pembayaran di bulan terpilih.
  Map<String, String> _paid = {};
  int? _year;
  int? _month;
  int _accountVersion = 0;
  bool _isLoading = false;
  String? _error;

  TransactionState? _tx;
  VoidCallback? _txListener;

  int? get selectedYear => _year;
  int? get selectedMonth => _month;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Semua tagihan: yang aktif dulu, lalu diurutkan per tanggal jatuh tempo.
  UnmodifiableListView<RecurringExpense> get expenses {
    final list = [..._expenses]..sort((a, b) {
        if (a.active != b.active) return a.active ? -1 : 1;
        return a.dueDay.compareTo(b.dueDay);
      });
    return UnmodifiableListView(list);
  }

  List<RecurringExpense> get activeExpenses =>
      expenses.where((e) => e.active).toList();

  // ---------------------------------------------------------------------------
  // Hubungan dengan TransactionState
  // ---------------------------------------------------------------------------

  void bindTo(TransactionState tx) {
    unbind();
    _tx = tx;
    _accountVersion = tx.accountVersion;
    _txListener = () {
      if (tx.accountVersion != _accountVersion) {
        // Akun berganti: jangan tampilkan tagihan akun sebelumnya.
        _accountVersion = tx.accountVersion;
        _expenses = [];
        _paid = {};
        loadMonth(tx.selectedYear, tx.selectedMonth);
      } else if (tx.selectedYear != _year || tx.selectedMonth != _month) {
        loadMonth(tx.selectedYear, tx.selectedMonth);
      } else {
        // Status lunas bergantung pada transaksi (mis. pembayaran dihapus).
        notifyListeners();
      }
    };
    tx.addListener(_txListener!);
    loadMonth(tx.selectedYear, tx.selectedMonth);
  }

  void unbind() {
    if (_tx != null && _txListener != null) _tx!.removeListener(_txListener!);
    _tx = null;
    _txListener = null;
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
      final expenses = await _repo.getAll();
      final payments = await _repo.getPaymentsByMonth(year, month);
      if (isStale()) return;
      _expenses = expenses;
      _paid = {for (final p in payments) p.recurringId: p.transactionId};
    } catch (e) {
      if (isStale()) return;
      _expenses = [];
      _paid = {};
      _error = 'Gagal memuat pengeluaran wajib: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Status & ringkasan
  // ---------------------------------------------------------------------------

  /// Transaksi yang dipakai untuk membayar [recurringId] bulan ini, jika ada
  /// dan masih ada di daftar transaksi.
  TransactionModel? paymentFor(String recurringId) {
    final txId = _paid[recurringId];
    if (txId == null) return null;
    return _tx?.findById(txId);
  }

  bool isPaid(String recurringId) {
    final txId = _paid[recurringId];
    if (txId == null) return false;
    final tx = _tx;
    // Selama daftar transaksi bulan yang sama sudah termuat, pastikan
    // transaksinya masih ada (bisa saja sudah dihapus pengguna).
    if (tx != null &&
        !tx.isLoading &&
        tx.selectedYear == _year &&
        tx.selectedMonth == _month) {
      return tx.findById(txId) != null;
    }
    return true;
  }

  DateTime _today() {
    final n = _clock();
    return DateTime(n.year, n.month, n.day);
  }

  RecurringStatus statusOf(RecurringExpense e) {
    if (isPaid(e.id)) return RecurringStatus.paid;
    final year = _year ?? _clock().year;
    final month = _month ?? _clock().month;
    final due = e.dueDateIn(year, month);
    final today = _today();
    if (today.isAfter(due)) return RecurringStatus.overdue;
    if (due.difference(today).inDays <= 3) return RecurringStatus.dueSoon;
    return RecurringStatus.upcoming;
  }

  /// Perkiraan total tagihan wajib aktif per bulan.
  double get totalMonthly =>
      activeExpenses.fold(0.0, (sum, e) => sum + e.amount);

  /// Total yang sudah dibayar bulan ini (pakai nominal transaksi asli).
  double get totalPaid => activeExpenses
      .where((e) => isPaid(e.id))
      .fold(0.0, (sum, e) => sum + (paymentFor(e.id)?.amountIdr ?? e.amount));

  /// Total tagihan aktif yang belum dibayar bulan ini.
  double get totalUnpaid => activeExpenses
      .where((e) => !isPaid(e.id))
      .fold(0.0, (sum, e) => sum + e.amount);

  int get paidCount => activeExpenses.where((e) => isPaid(e.id)).length;

  List<RecurringExpense> get overdue => activeExpenses
      .where((e) => statusOf(e) == RecurringStatus.overdue)
      .toList();

  List<RecurringExpense> get dueSoon => activeExpenses
      .where((e) => statusOf(e) == RecurringStatus.dueSoon)
      .toList();

  // ---------------------------------------------------------------------------
  // Aksi
  // ---------------------------------------------------------------------------

  Future<void> upsert(RecurringExpense e) async {
    await _repo.upsert(e);
    await _reload();
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    await _reload();
  }

  /// Tanggal default pembayaran: hari ini jika bulan terpilih adalah bulan
  /// berjalan, selain itu tanggal jatuh temponya di bulan terpilih.
  DateTime defaultPayDate(RecurringExpense e) {
    final now = _clock();
    final year = _year ?? now.year;
    final month = _month ?? now.month;
    if (year == now.year && month == now.month) return _today();
    return e.dueDateIn(year, month);
  }

  /// Bayar tagihan [e] untuk bulan terpilih: membuat transaksi pengeluaran
  /// lalu menandainya lunas. Mengembalikan transaksi yang dibuat.
  Future<TransactionModel> pay(
    RecurringExpense e, {
    double? amount,
    DateTime? date,
  }) async {
    final tx = _tx;
    if (tx == null) {
      throw StateError('RecurringExpenseState belum di-bindTo TransactionState');
    }
    final year = _year!;
    final month = _month!;
    final value = amount ?? e.amount;
    final t = TransactionModel.create(
      amount: value,
      currency: 'IDR',
      amountIdr: value,
      categoryId: e.categoryId,
      type: TransactionType.expense,
      date: date ?? defaultPayDate(e),
      note: e.name,
    );
    await tx.add(t);
    await _repo.savePayment(RecurringPayment(
      recurringId: e.id,
      year: year,
      month: month,
      transactionId: t.id,
    ));
    _paid[e.id] = t.id;
    notifyListeners();
    return t;
  }

  /// Batalkan pembayaran bulan ini: hapus catatan pembayaran DAN transaksinya.
  Future<void> cancelPayment(RecurringExpense e) async {
    final year = _year!;
    final month = _month!;
    final txId = _paid[e.id];
    await _repo.deletePayment(e.id, year, month);
    _paid.remove(e.id);
    notifyListeners();
    if (txId != null && _tx?.findById(txId) != null) {
      await _tx!.delete(txId);
    }
  }

  Future<void> _reload() {
    final now = _clock();
    return loadMonth(_year ?? now.year, _month ?? now.month);
  }

  bool _disposed = false;

  /// Pemuatan async bisa selesai setelah state dibuang (mis. halaman ditutup
  /// saat test); jangan memberi notifikasi pada object yang sudah dibuang.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unbind();
    super.dispose();
  }
}

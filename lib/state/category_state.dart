import 'package:flutter/foundation.dart' hide Category;
import 'package:uuid/uuid.dart';

import '../models/category.dart';
import '../models/transaction_model.dart';
import '../services/category_repository.dart';
import '../utils/category_colors.dart';
import 'transaction_state.dart';

/// Semua kategori: bawaan aplikasi + buatan pengguna.
class CategoryState extends ChangeNotifier {
  CategoryState(this._repo);

  final CategoryRepository _repo;

  /// Panjang nama maksimal, supaya tetap muat di sel dan kartu.
  static const int maxNameLength = 20;

  List<Category> _custom = [];
  int _accountVersion = 0;
  TransactionState? _tx;

  /// Muat kategori, lalu ikuti [TransactionState]: akun berganti atau data
  /// dipulihkan dari cloud → kategori dimuat ulang.
  void bindTo(TransactionState tx) {
    _tx?.removeListener(_onTransactionsChanged);
    _tx = tx..addListener(_onTransactionsChanged);
    _accountVersion = tx.accountVersion;
    load();
  }

  void _onTransactionsChanged() {
    final version = _tx!.accountVersion;
    if (version == _accountVersion) return;
    _accountVersion = version;
    _custom = []; // jangan tampilkan kategori akun sebelumnya
    notifyListeners();
    load();
  }

  Future<void> load() async {
    final account = _accountVersion;
    try {
      final result = await _repo.getAll();
      if (account != _accountVersion) return; // akun sudah berganti
      _custom = result;
      notifyListeners();
    } catch (e) {
      debugPrint('Gagal memuat kategori: $e');
    }
  }

  /// Kategori dengan [id], termasuk yang sudah dihapus pengguna. Kalau tidak
  /// ketemu, "Lainnya" supaya UI tidak crash.
  Category byId(String id) {
    for (final c in Category.defaults.followedBy(_custom)) {
      if (c.id == id) return c;
    }
    return Category.defaults.firstWhere((c) => c.id == 'lainnya');
  }

  bool isCustom(String id) => _custom.any((c) => c.id == id);

  /// Kategori yang bisa dipilih: bawaan dulu, lalu buatan pengguna. Yang sudah
  /// dihapus tidak ikut, kecuali [keep] mengembalikan true untuk id-nya.
  List<Category> ofType(
    TransactionType type, {
    bool Function(String id)? keep,
  }) => [
    for (final c in Category.defaults.followedBy(_custom))
      if (c.type == type && (!c.archived || (keep?.call(c.id) ?? false))) c,
  ];

  /// Pesan error untuk nama kategori, atau null kalau boleh dipakai.
  /// [exceptId] = kategori yang sedang diubah.
  String? validateName(
    String? value,
    TransactionType type, {
    String? exceptId,
  }) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Nama wajib diisi';
    final taken = ofType(type).any(
      (c) => c.id != exceptId && c.name.toLowerCase() == name.toLowerCase(),
    );
    return taken ? 'Kategori "$name" sudah ada' : null;
  }

  Future<Category> create({
    required String name,
    required TransactionType type,
    required int iconCodePoint,
  }) async {
    final category = Category(
      id: const Uuid().v4(),
      name: name.trim(),
      type: type,
      iconCodePoint: iconCodePoint,
      // Bergiliran, jadi beberapa kategori pertama pasti berbeda warna.
      colorIndex:
          _custom.where((c) => c.type == type).length %
          kCustomCategoryColors.length,
    );
    await save(category);
    return category;
  }

  /// Simpan perubahan nama/ikon. Error dilempar ke UI.
  Future<void> save(Category category) async {
    await _repo.upsert(category);
    await load();
  }

  /// Hapus dari pilihan. Datanya tetap disimpan supaya transaksi dan anggaran
  /// lama masih menampilkan nama dan ikonnya.
  Future<void> archive(Category category) =>
      save(category.copyWith(archived: true));

  @override
  void dispose() {
    _tx?.removeListener(_onTransactionsChanged);
    super.dispose();
  }
}

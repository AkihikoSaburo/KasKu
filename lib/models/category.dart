import 'package:material_ui/material_ui.dart';

import 'transaction_model.dart';

/// Kategori transaksi. Ikon disimpan sebagai `iconCodePoint` (int) supaya
/// mudah disimpan di SQLite/Firestore; ubah kembali ke ikon lewat
/// `categoryIcon()` di `lib/utils/category_icons.dart`.
class Category {
  const Category({
    required this.id,
    required this.name,
    required this.type,
    required this.iconCodePoint,
  });

  final String id;
  final String name;
  final TransactionType type;
  final int iconCodePoint;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        name: json['name'] as String,
        type: TransactionType.values.byName(json['type'] as String),
        iconCodePoint: json['iconCodePoint'] as int,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'iconCodePoint': iconCodePoint,
      };

  /// Untuk SQLite bentuknya sama dengan JSON (semua kolom sudah tipe dasar).
  factory Category.fromMap(Map<String, dynamic> map) => Category.fromJson(map);
  Map<String, dynamic> toMap() => toJson();

  /// Kategori bawaan aplikasi.
  static final List<Category> defaults = [
    // Pengeluaran
    Category(
        id: 'makan',
        name: 'Makan',
        type: TransactionType.expense,
        iconCodePoint: Icons.restaurant.codePoint),
    Category(
        id: 'transport',
        name: 'Transport',
        type: TransactionType.expense,
        iconCodePoint: Icons.directions_bus.codePoint),
    Category(
        id: 'kos',
        name: 'Kos',
        type: TransactionType.expense,
        iconCodePoint: Icons.home.codePoint),
    Category(
        id: 'kuliah',
        name: 'Kuliah',
        type: TransactionType.expense,
        iconCodePoint: Icons.school.codePoint),
    Category(
        id: 'hiburan',
        name: 'Hiburan',
        type: TransactionType.expense,
        iconCodePoint: Icons.movie.codePoint),
    Category(
        id: 'lainnya',
        name: 'Lainnya',
        type: TransactionType.expense,
        iconCodePoint: Icons.more_horiz.codePoint),
    // Pemasukan
    Category(
        id: 'kiriman',
        name: 'Kiriman',
        type: TransactionType.income,
        iconCodePoint: Icons.family_restroom.codePoint),
    Category(
        id: 'beasiswa',
        name: 'Beasiswa',
        type: TransactionType.income,
        iconCodePoint: Icons.workspace_premium.codePoint),
    Category(
        id: 'gaji',
        name: 'Gaji',
        type: TransactionType.income,
        iconCodePoint: Icons.payments.codePoint),
  ];

  static List<Category> ofType(TransactionType type) =>
      defaults.where((c) => c.type == type).toList();

  /// Cari kategori bawaan berdasarkan id. Kalau tidak ketemu, kembalikan
  /// kategori "Lainnya" agar UI tidak crash.
  static Category byId(String id) => defaults.firstWhere(
        (c) => c.id == id,
        orElse: () => defaults.firstWhere((c) => c.id == 'lainnya'),
      );

  @override
  bool operator ==(Object other) => other is Category && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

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
    this.colorIndex = 0,
    this.archived = false,
  });

  final String id;
  final String name;
  final TransactionType type;
  final int iconCodePoint;

  /// Urutan warna untuk kategori buatan pengguna (lihat `categoryColor()`).
  /// Kategori bawaan punya warna sendiri, jadi nilai ini tidak dipakai.
  final int colorIndex;

  /// Sudah dihapus pengguna: tidak bisa dipilih lagi, tetapi transaksi lama
  /// tetap memakai nama dan ikonnya.
  final bool archived;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        name: json['name'] as String,
        type: TransactionType.values.byName(json['type'] as String),
        iconCodePoint: json['iconCodePoint'] as int,
        colorIndex: json['colorIndex'] as int,
        archived: json['archived'] as bool,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'iconCodePoint': iconCodePoint,
        'colorIndex': colorIndex,
        'archived': archived,
      };

  /// Untuk SQLite bentuknya sama dengan JSON, kecuali bool disimpan 0/1.
  factory Category.fromMap(Map<String, dynamic> map) =>
      Category.fromJson({...map, 'archived': map['archived'] == 1});
  Map<String, dynamic> toMap() => {...toJson(), 'archived': archived ? 1 : 0};

  Category copyWith({String? name, int? iconCodePoint, bool? archived}) =>
      Category(
        id: id,
        name: name ?? this.name,
        type: type,
        iconCodePoint: iconCodePoint ?? this.iconCodePoint,
        colorIndex: colorIndex,
        archived: archived ?? this.archived,
      );

  /// Kategori bawaan aplikasi. Kategori buatan pengguna ada di
  /// `CategoryState`; cari kategori dari id lewat `CategoryState.byId`.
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
    // Tidak bisa dipilih lagi (diganti kategori buatan sendiri). Tetap ada
    // untuk transaksi lama dan untuk id yang tidak dikenal.
    Category(
        id: 'lainnya',
        name: 'Lainnya',
        type: TransactionType.expense,
        iconCodePoint: Icons.more_horiz.codePoint,
        archived: true),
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

  /// Kategori bawaan yang bisa dipilih.
  static List<Category> ofType(TransactionType type) =>
      defaults.where((c) => c.type == type && !c.archived).toList();

  @override
  bool operator ==(Object other) =>
      other is Category &&
      other.id == id &&
      other.name == name &&
      other.type == type &&
      other.iconCodePoint == iconCodePoint &&
      other.colorIndex == colorIndex &&
      other.archived == archived;

  @override
  int get hashCode =>
      Object.hash(id, name, type, iconCodePoint, colorIndex, archived);
}

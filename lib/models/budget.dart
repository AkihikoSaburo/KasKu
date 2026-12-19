/// Anggaran (batas pengeluaran) satu kategori untuk satu bulan.
class Budget {
  const Budget({
    required this.id,
    required this.categoryId,
    required this.year,
    required this.month,
    required this.limit,
  });

  final String id;
  final String categoryId;
  final int year;

  /// 1–12.
  final int month;

  /// Batas pengeluaran dalam IDR.
  final double limit;

  factory Budget.fromJson(Map<String, dynamic> json) => Budget(
        id: json['id'] as String,
        categoryId: json['categoryId'] as String,
        year: json['year'] as int,
        month: json['month'] as int,
        limit: (json['limit'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'categoryId': categoryId,
        'year': year,
        'month': month,
        'limit': limit,
      };

  /// Untuk SQLite. Catatan: `limit` adalah kata kunci SQL, jadi di tabel
  /// sebaiknya kolomnya diberi tanda kutip ("limit") atau di-rename saat
  /// membuat tabel.
  factory Budget.fromMap(Map<String, dynamic> map) => Budget.fromJson(map);
  Map<String, dynamic> toMap() => toJson();

  Budget copyWith({
    String? id,
    String? categoryId,
    int? year,
    int? month,
    double? limit,
  }) {
    return Budget(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      year: year ?? this.year,
      month: month ?? this.month,
      limit: limit ?? this.limit,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Budget &&
      other.id == id &&
      other.categoryId == categoryId &&
      other.year == year &&
      other.month == month &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(id, categoryId, year, month, limit);
}

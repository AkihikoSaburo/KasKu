import 'package:uuid/uuid.dart';

/// Jenis transaksi: pemasukan atau pengeluaran.
enum TransactionType { income, expense }

/// Status sinkronisasi ke Firestore.
/// `draft` = baru ada di HP, `synced` = sudah terkirim ke server.
enum SyncStatus { draft, synced }

/// Satu transaksi keuangan.
///
/// Sengaja TIDAK diberi nama `Transaction` karena bentrok dengan class
/// `Transaction` milik paket `sqflite`.
class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.amount,
    required this.currency,
    required this.amountIdr,
    required this.categoryId,
    required this.type,
    required this.date,
    this.note,
    this.syncStatus = SyncStatus.draft,
    required this.updatedAt,
  });

  /// Membuat transaksi baru dengan `id` UUID v4 yang dibuat di HP,
  /// jadi tetap bisa dibuat saat offline.
  factory TransactionModel.create({
    required double amount,
    required String currency,
    required double amountIdr,
    required String categoryId,
    required TransactionType type,
    required DateTime date,
    String? note,
  }) {
    return TransactionModel(
      id: const Uuid().v4(),
      amount: amount,
      currency: currency,
      amountIdr: amountIdr,
      categoryId: categoryId,
      type: type,
      date: date,
      note: note,
      updatedAt: DateTime.now(),
    );
  }

  final String id;

  /// Nominal dalam mata uang asli.
  final double amount;

  /// Kode ISO mata uang, mis. "IDR", "USD".
  final String currency;

  /// Hasil konversi ke IDR (sama dengan [amount] jika [currency] == "IDR").
  final double amountIdr;
  final String categoryId;
  final TransactionType type;
  final DateTime date;
  final String? note;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  bool get isExpense => type == TransactionType.expense;
  bool get isIncome => type == TransactionType.income;

  // ---------------------------------------------------------------------------
  // JSON (untuk Firestore / API). DateTime disimpan sebagai string ISO-8601.
  // ---------------------------------------------------------------------------

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['id'] as String,
      amount: (json['amount'] as num).toDouble(),
      currency: json['currency'] as String,
      amountIdr: (json['amountIdr'] as num).toDouble(),
      categoryId: json['categoryId'] as String,
      type: TransactionType.values.byName(json['type'] as String),
      date: _parseDate(json['date']),
      note: json['note'] as String?,
      syncStatus: json['syncStatus'] == null
          ? SyncStatus.draft
          : SyncStatus.values.byName(json['syncStatus'] as String),
      updatedAt: _parseDate(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'amount': amount,
      'currency': currency,
      'amountIdr': amountIdr,
      'categoryId': categoryId,
      'type': type.name,
      'date': date.toIso8601String(),
      'note': note,
      'syncStatus': syncStatus.name,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  // ---------------------------------------------------------------------------
  // Map (untuk SQLite). DateTime -> millisecondsSinceEpoch (int),
  // enum -> .name (String).
  // ---------------------------------------------------------------------------

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    return TransactionModel(
      id: map['id'] as String,
      amount: (map['amount'] as num).toDouble(),
      currency: map['currency'] as String,
      amountIdr: (map['amountIdr'] as num).toDouble(),
      categoryId: map['categoryId'] as String,
      type: TransactionType.values.byName(map['type'] as String),
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      note: map['note'] as String?,
      syncStatus: SyncStatus.values.byName(map['syncStatus'] as String),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
      'currency': currency,
      'amountIdr': amountIdr,
      'categoryId': categoryId,
      'type': type.name,
      'date': date.millisecondsSinceEpoch,
      'note': note,
      'syncStatus': syncStatus.name,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  /// Salin dengan beberapa field diganti.
  /// Pakai `clearNote: true` untuk mengosongkan catatan.
  TransactionModel copyWith({
    String? id,
    double? amount,
    String? currency,
    double? amountIdr,
    String? categoryId,
    TransactionType? type,
    DateTime? date,
    String? note,
    bool clearNote = false,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      amountIdr: amountIdr ?? this.amountIdr,
      categoryId: categoryId ?? this.categoryId,
      type: type ?? this.type,
      date: date ?? this.date,
      note: clearNote ? null : (note ?? this.note),
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TransactionModel &&
      other.id == id &&
      other.amount == amount &&
      other.currency == currency &&
      other.amountIdr == amountIdr &&
      other.categoryId == categoryId &&
      other.type == type &&
      other.date == date &&
      other.note == note &&
      other.syncStatus == syncStatus &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, amount, currency, amountIdr, categoryId,
      type, date, note, syncStatus, updatedAt);

  @override
  String toString() =>
      'TransactionModel($id, ${type.name}, $amount $currency, $categoryId)';
}

/// Menerima DateTime, string ISO-8601, atau int (milidetik).
DateTime _parseDate(Object? value) {
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String) return DateTime.parse(value);
  throw FormatException('Format tanggal tidak dikenal: $value');
}

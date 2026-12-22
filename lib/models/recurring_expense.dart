/// Pengeluaran wajib yang berulang tiap bulan, mis. bayar kos, listrik, air,
/// WiFi. Satu object = satu tagihan rutin (bukan pembayarannya).
///
/// Pembayaran tiap bulan dicatat terpisah sebagai [RecurringPayment] yang
/// menunjuk ke transaksi pengeluaran, jadi [TransactionModel] tidak perlu
/// diubah.
class RecurringExpense {
  const RecurringExpense({
    required this.id,
    required this.name,
    required this.amount,
    required this.categoryId,
    required this.dueDay,
    this.note,
    this.active = true,
  });

  final String id;

  /// Nama tagihan, mis. "Bayar kos", "Token listrik".
  final String name;

  /// Perkiraan nominal per bulan dalam IDR. Saat membayar, nominal boleh
  /// diubah (tagihan listrik/air bisa beda tiap bulan).
  final double amount;
  final String categoryId;

  /// Tanggal jatuh tempo tiap bulan (1–28, supaya selalu ada di semua bulan).
  final int dueDay;
  final String? note;

  /// Tagihan nonaktif tidak dihitung (mis. sudah pindah kos).
  final bool active;

  /// Tanggal jatuh tempo pada [year]/[month].
  DateTime dueDateIn(int year, int month) => DateTime(year, month, dueDay);

  factory RecurringExpense.fromJson(Map<String, dynamic> json) =>
      RecurringExpense(
        id: json['id'] as String,
        name: json['name'] as String,
        amount: (json['amount'] as num).toDouble(),
        categoryId: json['categoryId'] as String,
        dueDay: json['dueDay'] as int,
        note: json['note'] as String?,
        active: json['active'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'categoryId': categoryId,
        'dueDay': dueDay,
        'note': note,
        'active': active,
      };

  /// SQLite tidak punya tipe bool → `active` disimpan sebagai 0/1.
  factory RecurringExpense.fromMap(Map<String, dynamic> map) =>
      RecurringExpense.fromJson({...map, 'active': map['active'] == 1});

  Map<String, dynamic> toMap() => {...toJson(), 'active': active ? 1 : 0};

  RecurringExpense copyWith({
    String? id,
    String? name,
    double? amount,
    String? categoryId,
    int? dueDay,
    String? note,
    bool clearNote = false,
    bool? active,
  }) {
    return RecurringExpense(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      dueDay: dueDay ?? this.dueDay,
      note: clearNote ? null : (note ?? this.note),
      active: active ?? this.active,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RecurringExpense &&
      other.id == id &&
      other.name == name &&
      other.amount == amount &&
      other.categoryId == categoryId &&
      other.dueDay == dueDay &&
      other.note == note &&
      other.active == active;

  @override
  int get hashCode =>
      Object.hash(id, name, amount, categoryId, dueDay, note, active);

  /// Template cepat untuk anak kos.
  static const List<({String name, String categoryId, int dueDay})> templates =
      [
    (name: 'Bayar kos', categoryId: 'kos', dueDay: 1),
    (name: 'Token listrik', categoryId: 'kos', dueDay: 5),
    (name: 'Air', categoryId: 'kos', dueDay: 5),
    (name: 'WiFi', categoryId: 'kos', dueDay: 10),
    (name: 'Laundry', categoryId: 'lainnya', dueDay: 15),
    (name: 'Gas / galon', categoryId: 'kos', dueDay: 20),
  ];
}

/// Catatan bahwa tagihan [recurringId] untuk [year]/[month] sudah dibayar
/// lewat transaksi [transactionId].
class RecurringPayment {
  const RecurringPayment({
    required this.recurringId,
    required this.year,
    required this.month,
    required this.transactionId,
  });

  final String recurringId;
  final int year;
  final int month;
  final String transactionId;

  factory RecurringPayment.fromJson(Map<String, dynamic> json) =>
      RecurringPayment(
        recurringId: json['recurringId'] as String,
        year: json['year'] as int,
        month: json['month'] as int,
        transactionId: json['transactionId'] as String,
      );

  Map<String, dynamic> toJson() => {
        'recurringId': recurringId,
        'year': year,
        'month': month,
        'transactionId': transactionId,
      };

  factory RecurringPayment.fromMap(Map<String, dynamic> map) =>
      RecurringPayment.fromJson(map);
  Map<String, dynamic> toMap() => toJson();
}

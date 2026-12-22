/// Kurs mata uang relatif terhadap [base].
///
/// Contoh: base = "USD", rates = {"USD": 1, "IDR": 16200, ...}
class ExchangeRate {
  const ExchangeRate({
    required this.base,
    required this.rates,
    required this.updatedAt,
  });

  final String base;
  final Map<String, double> rates;
  final DateTime updatedAt;

  /// Bisa membaca dua bentuk JSON:
  /// 1. Respons asli open.er-api.com:
  ///    `{"result":"success","base_code":"USD","time_last_update_unix":...,"rates":{...}}`
  /// 2. Hasil [toJson] milik class ini (untuk cache):
  ///    `{"base":"USD","updatedAt":<ms>,"rates":{...}}`
  factory ExchangeRate.fromJson(Map<String, dynamic> json) {
    final rawRates = json['rates'] as Map<String, dynamic>;
    final DateTime updatedAt;
    if (json['updatedAt'] != null) {
      updatedAt =
          DateTime.fromMillisecondsSinceEpoch(json['updatedAt'] as int);
    } else if (json['time_last_update_unix'] != null) {
      updatedAt = DateTime.fromMillisecondsSinceEpoch(
          (json['time_last_update_unix'] as int) * 1000);
    } else {
      updatedAt = DateTime.now();
    }
    return ExchangeRate(
      base: (json['base'] ?? json['base_code']) as String,
      rates: rawRates.map((k, v) => MapEntry(k, (v as num).toDouble())),
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'base': base,
        'rates': rates,
        'updatedAt': updatedAt.millisecondsSinceEpoch,
      };

  bool supports(String currency) =>
      currency == base || rates.containsKey(currency);

  /// Konversi [amount] dari mata uang [from] ke [to].
  ///
  /// Karena semua kurs relatif terhadap [base]:
  /// amount (from) -> base -> to.
  /// Melempar [ArgumentError] jika kode mata uang tidak ada di [rates].
  double convert(double amount, String from, String to) {
    if (from == to) return amount;
    final fromRate = from == base ? 1.0 : rates[from];
    final toRate = to == base ? 1.0 : rates[to];
    if (fromRate == null || fromRate == 0) {
      throw ArgumentError.value(from, 'from', 'Kurs tidak tersedia');
    }
    if (toRate == null) {
      throw ArgumentError.value(to, 'to', 'Kurs tidak tersedia');
    }
    return amount / fromRate * toRate;
  }
}

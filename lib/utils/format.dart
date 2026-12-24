import 'package:intl/intl.dart';

/// Kode mata uang yang bisa dipilih di form dan pengaturan.
const List<String> kSupportedCurrencies = [
  'IDR',
  'USD',
  'EUR',
  'SGD',
  'MYR',
  'JPY',
  'SAR',
  'AUD',
];

final NumberFormat _rupiah =
    NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);

/// 1500000 -> "Rp1.500.000"
String formatRupiah(double value) => _rupiah.format(value);

final NumberFormat _compactNumber = NumberFormat('#,##0.#', 'id_ID');

/// Rupiah ringkas untuk ruang sempit: 1500000 -> "Rp1,5 jt",
/// 937000 -> "Rp937rb", 950 -> "Rp950".
String formatRupiahCompact(double value) {
  final sign = value < 0 ? '-' : '';
  final v = value.abs();
  // Ambang 999.950 dst. supaya pembulatan tidak menghasilkan "1.000rb".
  if (v >= 999950000) return '${sign}Rp${_compactNumber.format(v / 1e9)} M';
  if (v >= 999950) return '${sign}Rp${_compactNumber.format(v / 1e6)} jt';
  if (v >= 1e3) return '${sign}Rp${_compactNumber.format(v / 1e3)}rb';
  return '$sign${formatRupiah(v)}';
}

/// Format nominal dalam mata uang apa pun. IDR tanpa desimal, lainnya 2 desimal.
String formatMoney(double value, String currency) {
  if (currency == 'IDR') return formatRupiah(value);
  return NumberFormat.currency(
    locale: 'id_ID',
    name: currency,
    symbol: '$currency ',
    decimalDigits: currencyHasDecimals(currency) ? 2 : 0,
  ).format(value);
}

/// DateTime(2026, 5) -> "Mei 2026". Perlu `initializeDateFormatting('id_ID')`
/// sudah dipanggil (lihat main.dart).
String formatMonth(DateTime month) => DateFormat('MMMM yyyy', 'id_ID').format(month);

/// "Senin, 3 Mei 2026"
String formatLongDate(DateTime date) =>
    DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(date);

/// "3 Mei"
String formatShortDate(DateTime date) => DateFormat('d MMM', 'id_ID').format(date);

final NumberFormat _amountInput = NumberFormat('#,##0.##', 'id_ID');

/// Isi awal field nominal: 1500000 -> "1.500.000", 12.5 -> "12,5".
String formatAmountInput(double value) => _amountInput.format(value);

/// Mata uang yang memakai angka di belakang koma.
bool currencyHasDecimals(String currency) =>
    currency != 'IDR' && currency != 'JPY';

/// Mengubah input pengguna seperti "1.500.000" atau "12,50" menjadi double.
/// Aturan:
/// - ada koma  -> koma = desimal, titik = ribuan ("1.500,75" -> 1500.75)
/// - tanpa koma, satu titik diikuti 1–2 digit di akhir -> desimal ("12.50")
/// - selain itu titik = ribuan ("1.500.000" -> 1500000)
double? parseAmount(String input) {
  var s = input.trim().replaceAll(' ', '');
  if (s.isEmpty) return null;
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else if (!RegExp(r'^\d+\.\d{1,2}$').hasMatch(s)) {
    s = s.replaceAll('.', '');
  }
  return double.tryParse(s);
}

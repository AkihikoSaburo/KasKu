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

/// Format nominal dalam mata uang apa pun. IDR tanpa desimal, lainnya 2 desimal.
String formatMoney(double value, String currency) {
  if (currency == 'IDR') return formatRupiah(value);
  return NumberFormat.currency(
    locale: 'id_ID',
    name: currency,
    symbol: '$currency ',
    decimalDigits: currency == 'JPY' ? 0 : 2,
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

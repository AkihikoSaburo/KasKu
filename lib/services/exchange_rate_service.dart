import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/exchange_rate.dart';

/// Error yang jelas untuk ditampilkan ke pengguna.
class ExchangeRateException implements Exception {
  const ExchangeRateException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Mengambil kurs dari https://open.er-api.com (gratis, tanpa API key).
///
/// [http.Client] diterima lewat constructor supaya di test bisa diganti
/// `MockClient` dari `package:http/testing.dart`.
class ExchangeRateService {
  ExchangeRateService(this._client, {this.timeout = const Duration(seconds: 10)});

  static const _baseUrl = 'https://open.er-api.com/v6/latest';

  final http.Client _client;
  final Duration timeout;

  /// GET /v6/latest/{base}
  Future<ExchangeRate> fetchRates(String base) async {
    final uri = Uri.parse('$_baseUrl/${base.toUpperCase()}');
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on TimeoutException {
      throw const ExchangeRateException(
          'Waktu habis saat mengambil kurs. Periksa koneksi internet.');
    } on http.ClientException {
      // Termasuk saat tidak ada internet (SocketException dibungkus http).
      throw const ExchangeRateException(
          'Tidak bisa terhubung ke server kurs. Periksa koneksi internet.');
    }

    if (response.statusCode != 200) {
      throw ExchangeRateException(
          'Server kurs membalas status ${response.statusCode}.');
    }

    final Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw const ExchangeRateException('Respons kurs tidak valid.');
    }

    if (body['result'] != 'success') {
      final type = body['error-type'] ?? 'tidak diketahui';
      throw ExchangeRateException('Gagal mengambil kurs ($type).');
    }
    return ExchangeRate.fromJson(body);
  }

  /// Ambil kurs lalu konversi [amount] dari [from] ke IDR.
  Future<double> convertToIdr(double amount, String from) async {
    if (from == 'IDR') return amount;
    final rate = await fetchRates(from);
    return rate.convert(amount, from, 'IDR');
  }
}

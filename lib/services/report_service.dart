import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ReportException implements Exception {
  const ReportException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Hasil pengiriman laporan.
class ReportResult {
  const ReportResult({required this.id, required this.title});
  final int id;
  final String title;
}

/// Operasi TULIS (POST) ke https://jsonplaceholder.typicode.com/posts.
/// Server ini hanya simulasi: data tidak benar-benar disimpan, tapi membalas
/// 201 + object dengan `id` baru.
class ReportService {
  ReportService(this._client, {this.timeout = const Duration(seconds: 10)});

  static final _uri = Uri.parse('https://jsonplaceholder.typicode.com/posts');

  final http.Client _client;
  final Duration timeout;

  Future<ReportResult> sendMonthlyReport({
    required String title,
    required String body,
    int userId = 1,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            _uri,
            headers: {'Content-Type': 'application/json; charset=UTF-8'},
            body: jsonEncode({'title': title, 'body': body, 'userId': userId}),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const ReportException(
          'Waktu habis saat mengirim laporan. Periksa koneksi internet.');
    } on http.ClientException {
      throw const ReportException(
          'Tidak bisa terhubung ke server. Periksa koneksi internet.');
    }

    if (response.statusCode != 201 && response.statusCode != 200) {
      throw ReportException('Server membalas status ${response.statusCode}.');
    }
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return ReportResult(
        id: (json['id'] as num).toInt(),
        title: json['title'] as String? ?? title,
      );
    } catch (_) {
      throw const ReportException('Respons server tidak valid.');
    }
  }
}

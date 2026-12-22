import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kasku/models/exchange_rate.dart';
import 'package:kasku/services/exchange_rate_service.dart';
import 'package:kasku/services/report_service.dart';

const _successBody = {
  'result': 'success',
  'base_code': 'USD',
  'time_last_update_unix': 1779062400,
  'rates': {'USD': 1, 'IDR': 16000.5, 'EUR': 0.9},
};

void main() {
  group('ExchangeRate', () {
    test('fromJson membaca respons open.er-api', () {
      final rate = ExchangeRate.fromJson(_successBody);
      expect(rate.base, 'USD');
      expect(rate.rates['IDR'], 16000.5);
      expect(rate.rates['USD'], 1.0); // int -> double
    });

    test('toJson lalu fromJson menghasilkan data yang sama', () {
      final rate = ExchangeRate.fromJson(_successBody);
      final again = ExchangeRate.fromJson(rate.toJson());
      expect(again.base, rate.base);
      expect(again.rates, rate.rates);
      expect(again.updatedAt, rate.updatedAt);
    });

    test('convert lewat mata uang base', () {
      final rate = ExchangeRate.fromJson(_successBody);
      expect(rate.convert(10, 'USD', 'IDR'), closeTo(160005, 0.001));
      expect(rate.convert(0.9, 'EUR', 'USD'), closeTo(1, 0.0001));
      expect(rate.convert(5, 'IDR', 'IDR'), 5);
      expect(() => rate.convert(1, 'XXX', 'IDR'), throwsArgumentError);
    });
  });

  group('ExchangeRateService', () {
    test('GET ke URL yang benar dan parse hasilnya', () async {
      late Uri calledUri;
      final client = MockClient((request) async {
        calledUri = request.url;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final rate = await ExchangeRateService(client).fetchRates('usd');
      expect(calledUri.toString(), 'https://open.er-api.com/v6/latest/USD');
      expect(rate.rates['IDR'], 16000.5);
    });

    test('status != 200 melempar ExchangeRateException', () {
      final client = MockClient((_) async => http.Response('oops', 500));
      expect(ExchangeRateService(client).fetchRates('USD'),
          throwsA(isA<ExchangeRateException>()));
    });

    test('result != success melempar ExchangeRateException', () {
      final client = MockClient((_) async => http.Response(
          jsonEncode({'result': 'error', 'error-type': 'unsupported-code'}),
          200));
      expect(ExchangeRateService(client).fetchRates('ABC'),
          throwsA(isA<ExchangeRateException>()));
    });

    test('timeout melempar ExchangeRateException', () {
      final client = MockClient((_) => Completer<http.Response>().future);
      final service = ExchangeRateService(client,
          timeout: const Duration(milliseconds: 10));
      expect(service.fetchRates('USD'), throwsA(isA<ExchangeRateException>()));
    });

    test('tanpa koneksi (ClientException) melempar ExchangeRateException', () {
      final client =
          MockClient((_) async => throw http.ClientException('no internet'));
      expect(ExchangeRateService(client).fetchRates('USD'),
          throwsA(isA<ExchangeRateException>()));
    });

    test('convertToIdr', () async {
      final client = MockClient(
          (_) async => http.Response(jsonEncode(_successBody), 200));
      final service = ExchangeRateService(client);
      expect(await service.convertToIdr(2, 'USD'), closeTo(32001, 0.001));
      expect(await service.convertToIdr(5000, 'IDR'), 5000);
    });
  });

  group('ReportService', () {
    test('POST JSON dan membaca id dari respons 201', () async {
      late http.Request sent;
      final client = MockClient((request) async {
        sent = request;
        return http.Response(
            jsonEncode({'id': 101, 'title': 'Laporan', 'body': 'x', 'userId': 1}),
            201);
      });
      final result = await ReportService(client)
          .sendMonthlyReport(title: 'Laporan', body: 'x');
      expect(sent.method, 'POST');
      expect(jsonDecode(sent.body), {'title': 'Laporan', 'body': 'x', 'userId': 1});
      expect(result.id, 101);
    });

    test('status error melempar ReportException', () {
      final client = MockClient((_) async => http.Response('', 503));
      expect(
          ReportService(client).sendMonthlyReport(title: 'a', body: 'b'),
          throwsA(isA<ReportException>()));
    });
  });
}

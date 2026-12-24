import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasku/utils/amount_input_formatter.dart';
import 'package:kasku/utils/format.dart';

/// `|` = posisi kursor.
TextEditingValue _value(String s) => TextEditingValue(
  text: s.replaceFirst('|', ''),
  selection: TextSelection.collapsed(offset: s.indexOf('|')),
);

String _show(TextEditingValue v) =>
    v.text.replaceRange(v.selection.end, v.selection.end, '|');

/// Tekan tombol satu per satu mulai dari [start]; `<` = backspace.
String _type(String start, String keys, {bool decimal = false}) {
  final formatter = AmountInputFormatter(allowDecimal: decimal);
  var value = _value(start);
  for (final key in keys.split('')) {
    final at = value.selection.end;
    final next = key == '<'
        ? TextEditingValue(
            text: value.text.replaceRange(at - 1, at, ''),
            selection: TextSelection.collapsed(offset: at - 1),
          )
        : TextEditingValue(
            text: value.text.replaceRange(at, at, key),
            selection: TextSelection.collapsed(offset: at + 1),
          );
    value = formatter.formatEditUpdate(value, next);
  }
  return _show(value);
}

String _paste(String text, {bool decimal = false}) =>
    AmountInputFormatter(allowDecimal: decimal)
        .formatEditUpdate(TextEditingValue.empty, _value('$text|'))
        .text;

void main() {
  test('titik ribuan muncul sendiri saat mengetik', () {
    expect(_type('|', '100'), '100|');
    expect(_type('|', '1000'), '1.000|');
    expect(_type('|', '1500000'), '1.500.000|');
    expect(_type('|', '007'), '7|');
  });

  test('backspace merapikan titik dan tidak macet di titik', () {
    expect(_type('1.000|', '<'), '100|');
    expect(_type('1.234.|567', '<'), '123|.567');
    expect(_type('5|', '<'), '|');
  });

  test('kursor tetap di tempatnya saat mengedit di tengah', () {
    expect(_type('1|.000', '2'), '12|.000');
    expect(_type('12.3|45', '9'), '123.9|45');
    expect(_type('|1.000', '5'), '5|1.000');
  });

  test('IDR: titik dan koma yang diketik diabaikan', () {
    // Kebiasaan mengetik titik sendiri tetap menghasilkan nominal yang benar.
    expect(_type('|', '1.000'), '1.000|');
    expect(_type('|', '12,5'), '125|');
  });

  test(
    'mata uang asing: titik atau koma menjadi desimal, maksimal 2 angka',
    () {
      expect(_type('|', '12.50', decimal: true), '12,50|');
      expect(_type('|', '1234,567', decimal: true), '1.234,56|');
      expect(_type('|', ',5', decimal: true), '0,5|');
      expect(_type('|', '1,2,3', decimal: true), '1,23|');
    },
  );

  test('tempelan dengan berbagai format', () {
    expect(_paste('Rp 1.500.000'), '1.500.000');
    expect(_paste('1500000'), '1.500.000');
    expect(_paste('15000.50'), '15.000');
    expect(_paste('12.50', decimal: true), '12,50');
  });

  test('terlalu panjang ditolak', () {
    expect(_type('|', '1234567890123'), '123.456.789.012|');
  });

  test('hasil formatAmountInput terbaca kembali oleh parseAmount', () {
    for (final v in [0.5, 12.5, 100.0, 1000.0, 1234.56, 1500000.0]) {
      expect(parseAmount(formatAmountInput(v)), v);
    }
    expect(formatAmountInput(1500000), '1.500.000');
  });
}

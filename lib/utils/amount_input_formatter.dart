import 'package:flutter/services.dart';

/// Memberi titik ribuan otomatis saat nominal diketik: `1000` → `1.000`.
///
/// Hasilnya selalu bisa dibaca kembali dengan `parseAmount()`.
class AmountInputFormatter extends TextInputFormatter {
  const AmountInputFormatter({this.allowDecimal = false});

  /// Boleh memakai desimal (maksimal 2 angka) di belakang koma, mis. untuk
  /// USD. Titik yang diketik dianggap koma, karena sebagian keyboard angka
  /// hanya punya titik.
  final bool allowDecimal;

  /// Batas digit sebelum koma (ratusan miliar).
  static const int maxDigits = 12;

  static final RegExp _separator = RegExp('[.,]');
  static final RegExp _notAmount = RegExp('[^0-9,]');
  static final RegExp _pastedDecimal = RegExp(r'\.(\d{1,2})$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text;
    var cursor = newValue.selection.isValid
        ? newValue.selection.end
        : text.length;

    final typed = text.length == oldValue.text.length + 1 && cursor > 0
        ? text[cursor - 1]
        : '';
    if (_separator.hasMatch(typed)) {
      final after = text.substring(cursor).replaceAll(RegExp(r'\D'), '');
      if (!allowDecimal || oldValue.text.contains(',') || after.length > 2) {
        return oldValue;
      }
      text = text.replaceRange(cursor - 1, cursor, ',');
    } else if (_deletedDot(oldValue, text, cursor) && cursor > 0) {
      // Backspace tepat di belakang titik: hapus angka di depannya. Kalau
      // tidak, titiknya langsung muncul lagi dan backspace terasa macet.
      text = text.replaceRange(cursor - 1, cursor, '');
      cursor--;
    } else if (oldValue.text.isEmpty && !text.contains(',')) {
      // Tempelan seperti "12.50": titik di sini desimal, bukan ribuan.
      if (_separator.allMatches(text).length == 1) {
        text = text.replaceFirstMapped(_pastedDecimal, (m) => ',${m[1]}');
      }
    }

    // Kursor dihitung dari kanan: titik baru hanya muncul di kiri, jadi jumlah
    // angka di kanan kursor tidak berubah.
    final right = text.substring(cursor).replaceAll(_notAmount, '').length;
    final formatted = _format(text.replaceAll(_notAmount, ''));
    if (formatted == null) return oldValue;

    var offset = formatted.length;
    for (var passed = 0; offset > 0 && passed < right; offset--) {
      if (formatted[offset - 1] != '.') passed++;
    }
    // Di kiri titik, supaya kursor menempel ke angka yang baru diketik.
    if (offset > 0 && right > 0 && formatted[offset - 1] == '.') offset--;

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  static bool _deletedDot(TextEditingValue old, String text, int cursor) =>
      old.selection.isCollapsed &&
      old.selection.end == cursor + 1 &&
      old.text.length == text.length + 1 &&
      old.text[cursor] == '.';

  /// [raw] hanya berisi angka dan koma. null = terlalu panjang.
  String? _format(String raw) {
    final comma = raw.indexOf(',');
    var digits = comma == -1 ? raw : raw.substring(0, comma);
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.length > maxDigits) return null;

    final grouped = digits.replaceAllMapped(
      RegExp(r'\d(?=(\d{3})+$)'),
      (m) => '${m[0]}.',
    );
    if (comma == -1 || !allowDecimal) return grouped;
    final decimals = raw.substring(comma + 1).replaceAll(',', '');
    return '${grouped.isEmpty ? '0' : grouped},'
        '${decimals.length > 2 ? decimals.substring(0, 2) : decimals}';
  }
}

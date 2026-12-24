import 'format.dart';

String? validateEmail(String? value) {
  final v = value?.trim() ?? '';
  if (v.isEmpty) return 'Email wajib diisi';
  final ok = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$').hasMatch(v);
  return ok ? null : 'Format email tidak valid';
}

String? validatePassword(String? value) {
  final v = value ?? '';
  if (v.isEmpty) return 'Password wajib diisi';
  if (v.length < 6) return 'Password minimal 6 karakter';
  return null;
}

/// Nominal wajib diisi dan lebih dari 0.
String? validateAmount(String? value) {
  final amount = parseAmount(value ?? '');
  if (amount == null || amount <= 0) return 'Masukkan angka > 0';
  return null;
}

import 'package:material_ui/material_ui.dart';

/// Penyimpanan preferensi pengguna (tema dan mata uang default).
///
/// [SettingsState] hanya mengenal interface ini, jadi implementasinya bisa
/// diganti: [SharedPrefsSettingsStorage] di aplikasi, [InMemorySettingsStorage]
/// di test (tanpa plugin native).
abstract class SettingsStorage {
  /// Tema tersimpan, atau null kalau belum pernah disimpan / nilainya tidak
  /// dikenal.
  ThemeMode? readThemeMode();

  /// Kode mata uang tersimpan, atau null kalau belum pernah disimpan.
  String? readDefaultCurrency();

  Future<void> saveThemeMode(ThemeMode mode);
  Future<void> saveDefaultCurrency(String currency);
}

/// Penyimpanan di memori: nilai hilang saat aplikasi ditutup. Default untuk
/// [AppProviders] supaya widget test dan integration test tidak perlu
/// shared_preferences.
class InMemorySettingsStorage implements SettingsStorage {
  InMemorySettingsStorage({this._themeMode, this._defaultCurrency});

  ThemeMode? _themeMode;
  String? _defaultCurrency;

  @override
  ThemeMode? readThemeMode() => _themeMode;

  @override
  String? readDefaultCurrency() => _defaultCurrency;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _themeMode = mode;

  @override
  Future<void> saveDefaultCurrency(String currency) async =>
      _defaultCurrency = currency;
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../storage/settings_storage.dart';

/// Pengaturan aplikasi: tema dan mata uang default.
///
/// Nilai awal dibaca dari [SettingsStorage] (shared_preferences di aplikasi),
/// dan setiap perubahan langsung disimpan ke sana.
class SettingsState extends ChangeNotifier {
  SettingsState(this._storage)
    : _themeMode = _storage.readThemeMode() ?? ThemeMode.system,
      _defaultCurrency = _storage.readDefaultCurrency() ?? 'IDR';

  final SettingsStorage _storage;
  ThemeMode _themeMode;
  String _defaultCurrency;

  ThemeMode get themeMode => _themeMode;
  String get defaultCurrency => _defaultCurrency;

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    // UI tidak perlu menunggu penulisan ke disk.
    unawaited(_storage.saveThemeMode(mode));
  }

  void setDefaultCurrency(String currency) {
    if (currency == _defaultCurrency) return;
    _defaultCurrency = currency;
    notifyListeners();
    unawaited(_storage.saveDefaultCurrency(currency));
  }
}

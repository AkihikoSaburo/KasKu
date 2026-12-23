import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/format.dart';
import 'settings_storage.dart';

/// [SettingsStorage] berbasis shared_preferences.
///
/// Memakai [SharedPreferencesWithCache]: semua nilai dibaca sekali saat
/// [create] (sebelum `runApp`), lalu dibaca sinkron dari cache. Jadi tema
/// tersimpan langsung dipakai di frame pertama, tanpa kedip tema default.
class SharedPrefsSettingsStorage implements SettingsStorage {
  SharedPrefsSettingsStorage._(this._prefs);

  static const String themeModeKey = 'theme_mode';
  static const String defaultCurrencyKey = 'default_currency';

  final SharedPreferencesWithCache _prefs;

  static Future<SharedPrefsSettingsStorage> create() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {themeModeKey, defaultCurrencyKey},
      ),
    );
    return SharedPrefsSettingsStorage._(prefs);
  }

  /// Disimpan sebagai `ThemeMode.name` ('system' / 'light' / 'dark').
  @override
  ThemeMode? readThemeMode() {
    final name = _prefs.getString(themeModeKey);
    for (final mode in ThemeMode.values) {
      if (mode.name == name) return mode;
    }
    return null;
  }

  /// Kode yang tidak ada di [kSupportedCurrencies] (mis. dari versi lama)
  /// diabaikan, supaya pilihan mata uang di form tetap valid.
  @override
  String? readDefaultCurrency() {
    final code = _prefs.getString(defaultCurrencyKey);
    return kSupportedCurrencies.contains(code) ? code : null;
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) =>
      _prefs.setString(themeModeKey, mode.name);

  @override
  Future<void> saveDefaultCurrency(String currency) =>
      _prefs.setString(defaultCurrencyKey, currency);
}

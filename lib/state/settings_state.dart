import 'package:material_ui/material_ui.dart';

/// Pengaturan aplikasi. Untuk sekarang hanya di memori; penyimpanan ke
/// shared_preferences ditambahkan nanti (cukup isi nilai awal lewat
/// constructor dan panggil penyimpanan di setter).
class SettingsState extends ChangeNotifier {
    SettingsState({
    this._themeMode = ThemeMode.system,
    this._defaultCurrency = 'IDR',
  });

  ThemeMode _themeMode;
  String _defaultCurrency;

  ThemeMode get themeMode => _themeMode;
  String get defaultCurrency => _defaultCurrency;

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
  }

  void setDefaultCurrency(String currency) {
    if (currency == _defaultCurrency) return;
    _defaultCurrency = currency;
    notifyListeners();
  }
}

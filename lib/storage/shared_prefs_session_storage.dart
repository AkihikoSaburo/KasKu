import 'package:shared_preferences/shared_preferences.dart';

import 'session_storage.dart';

/// [SessionStorage] berbasis shared_preferences: pengguna tetap masuk setelah
/// aplikasi ditutup, sampai menekan Keluar.
///
/// SEMENTARA: digantikan sesi Firebase Auth di langkah 4.
class SharedPrefsSessionStorage implements SessionStorage {
  SharedPrefsSessionStorage._(this._prefs);

  static const String emailKey = 'session_email';

  final SharedPreferencesWithCache _prefs;

  static Future<SharedPrefsSessionStorage> create() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {emailKey},
      ),
    );
    return SharedPrefsSessionStorage._(prefs);
  }

  @override
  String? readEmail() {
    final email = _prefs.getString(emailKey);
    return (email == null || email.isEmpty) ? null : email;
  }

  @override
  Future<void> saveEmail(String email) => _prefs.setString(emailKey, email);

  @override
  Future<void> clear() => _prefs.remove(emailKey);
}

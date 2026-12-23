/// Penyimpanan sesi login: email pengguna yang sedang masuk.
///
/// SEMENTARA, selama auth masih dummy. Saat Firebase Auth masuk (langkah 4),
/// sesi disimpan otomatis oleh Firebase, jadi interface ini dan
/// implementasinya bisa dihapus.
abstract class SessionStorage {
  /// Email yang sedang login, atau null kalau belum login / sudah keluar.
  String? readEmail();

  Future<void> saveEmail(String email);
  Future<void> clear();
}

/// Sesi di memori: hilang saat aplikasi ditutup. Default untuk
/// [AppProviders] supaya test tidak perlu shared_preferences.
class InMemorySessionStorage implements SessionStorage {
  InMemorySessionStorage({this._email});

  String? _email;

  @override
  String? readEmail() => _email;

  @override
  Future<void> saveEmail(String email) async => _email = email;

  @override
  Future<void> clear() async => _email = null;
}

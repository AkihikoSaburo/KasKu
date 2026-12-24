import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'kasku_database.dart';

/// Database SQLite terpisah untuk setiap akun: `kasku_{uid}.db`.
///
/// Repository memanggil [current] di setiap operasi, jadi selalu memakai
/// database akun yang SEDANG masuk. Tanpa pemisahan ini, akun yang masuk
/// berikutnya di HP yang sama melihat (dan mengirim ke Firestore) data akun
/// sebelumnya.
class AccountDatabases {
  AccountDatabases({
    required this.currentUid,
    this._factory,
    this.directory,
  });

  /// uid akun yang sedang masuk, null kalau belum masuk.
  final String? Function() currentUid;

  /// Diganti di test; null = folder database aplikasi.
  final String? directory;
  final DatabaseFactory? _factory;

  final Map<String?, Future<Database>> _opened = {};

  static String fileNameFor(String uid) => 'kasku_$uid.db';

  /// Database akun yang sedang masuk. Kalau belum masuk: database kosong di
  /// memori, jadi tidak ada data akun lain yang terbaca.
  Future<Database> current() {
    final uid = currentUid();
    return _opened[uid] ??= _open(uid);
  }

  Future<Database> _open(String? uid) async {
    try {
      if (uid == null) {
        return await KasKuDatabase.open(
          factory: _factory,
          path: inMemoryDatabasePath,
        );
      }
      final dir =
          directory ?? await (_factory ?? databaseFactory).getDatabasesPath();
      final path = p.join(dir, fileNameFor(uid));
      await _adoptLegacy(p.join(dir, KasKuDatabase.fileName), path);
      return await KasKuDatabase.open(factory: _factory, path: path);
    } catch (_) {
      _opened.remove(uid); // supaya operasi berikutnya mencoba lagi
      rethrow;
    }
  }

  /// Versi lama memakai satu `kasku.db` untuk semua akun. File itu menjadi
  /// milik akun pertama yang masuk setelah pembaruan, dan hanya akun itu.
  Future<void> _adoptLegacy(String legacyPath, String path) async {
    if (await File(path).exists() || !await File(legacyPath).exists()) return;
    // Dibuka lalu ditutup dulu: sisa journal SQLite digabung ke file utama
    // sebelum namanya diganti.
    final legacy = await KasKuDatabase.open(
      factory: _factory,
      path: legacyPath,
    );
    await legacy.close();
    await File(legacyPath).rename(path);
  }
}

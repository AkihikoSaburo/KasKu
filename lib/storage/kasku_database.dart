import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'synced_tables.dart';

/// Database SQLite lokal KasKu. File-nya satu per akun, lihat `AccountDatabases`.
///
/// Lima tabel, sesuai `toMap()` di model:
/// - `transactions`: cache transaksi + status sinkron (`syncStatus` draft/synced)
/// - `budgets`: anggaran per kategori per bulan
/// - `recurring_expenses`: pengeluaran wajib (tagihan rutin)
/// - `recurring_payments`: catatan bayar tagihan per bulan,
///   PRIMARY KEY (recurringId, year, month)
/// - `categories` (versi 3): kategori buatan pengguna
///
/// Ditambah `pending_docs` (versi 2): antrean anggaran, tagihan, dan kategori
/// yang belum terkirim ke cloud.
///
/// Semua query di repository memakai parameter `?` (parameterized), tidak
/// pernah menyambung nilai ke string SQL.
class KasKuDatabase {
  KasKuDatabase._();

  /// Nama file versi lama (satu database untuk semua akun).
  static const String fileName = 'kasku.db';
  static const int version = 3;

  /// Membuka (dan membuat bila belum ada) database di folder database
  /// aplikasi. [factory] dan [path] bisa diganti di test, mis.
  /// `databaseFactoryFfi` + [inMemoryDatabasePath].
  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final dbFactory = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await dbFactory.getDatabasesPath(), fileName);
    return dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    // DateTime -> millisecondsSinceEpoch (INTEGER), enum -> .name (TEXT).
    batch.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        amount REAL NOT NULL,
        currency TEXT NOT NULL,
        amountIdr REAL NOT NULL,
        categoryId TEXT NOT NULL,
        type TEXT NOT NULL,
        date INTEGER NOT NULL,
        note TEXT,
        syncStatus TEXT NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''');
    batch.execute('CREATE INDEX idx_transactions_date ON transactions (date)');
    batch.execute(
      'CREATE INDEX idx_transactions_sync ON transactions (syncStatus)',
    );

    // "limit" kata kunci SQL, jadi nama kolomnya diberi tanda kutip.
    batch.execute('''
      CREATE TABLE budgets (
        id TEXT PRIMARY KEY,
        categoryId TEXT NOT NULL,
        year INTEGER NOT NULL,
        month INTEGER NOT NULL,
        "limit" REAL NOT NULL
      )
    ''');
    batch.execute('CREATE INDEX idx_budgets_month ON budgets (year, month)');

    batch.execute('''
      CREATE TABLE recurring_expenses (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        amount REAL NOT NULL,
        categoryId TEXT NOT NULL,
        dueDay INTEGER NOT NULL,
        note TEXT,
        active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    // Hapus tagihan -> catatan bayarnya ikut terhapus (ON DELETE CASCADE).
    batch.execute('''
      CREATE TABLE recurring_payments (
        recurringId TEXT NOT NULL
          REFERENCES recurring_expenses (id) ON DELETE CASCADE,
        year INTEGER NOT NULL,
        month INTEGER NOT NULL,
        transactionId TEXT NOT NULL,
        PRIMARY KEY (recurringId, year, month)
      )
    ''');

    await batch.commit(noResult: true);
    await _createCategories(db);
    await _createPendingDocs(db);
  }

  /// Hanya kategori buatan pengguna; kategori bawaan ada di kode
  /// (`Category.defaults`).
  static Future<void> _createCategories(Database db) => db.execute('''
        CREATE TABLE categories (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          type TEXT NOT NULL,
          iconCodePoint INTEGER NOT NULL,
          colorIndex INTEGER NOT NULL,
          archived INTEGER NOT NULL DEFAULT 0
        )
      ''');

  static Future<void> _createPendingDocs(Database db) => db.execute('''
        CREATE TABLE pending_docs (
          seq INTEGER PRIMARY KEY AUTOINCREMENT,
          collection TEXT NOT NULL,
          docId TEXT NOT NULL,
          UNIQUE (collection, docId)
        )
      ''');

  /// Versi 1 → 2: anggaran dan tagihan yang sudah ada masuk antrean, jadi
  /// ikut terkirim ke cloud setelah aplikasi diperbarui.
  /// Versi 2 → 3: tabel kategori buatan pengguna. Dibuat lebih dulu karena
  /// `SyncedTable.values` sudah menyebutnya.
  static Future<void> _onUpgrade(Database db, int from, int to) async {
    if (from < 3) await _createCategories(db);
    if (from < 2) {
      await _createPendingDocs(db);
      for (final table in SyncedTable.values) {
        await table.markPending(db);
      }
    }
  }
}

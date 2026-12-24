import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Database SQLite lokal KasKu. File-nya satu per akun, lihat `AccountDatabases`.
///
/// Empat tabel, sesuai `toMap()` di model:
/// - `transactions`: cache transaksi + status sinkron (`syncStatus` draft/synced)
/// - `budgets`: anggaran per kategori per bulan
/// - `recurring_expenses`: pengeluaran wajib (tagihan rutin)
/// - `recurring_payments`: catatan bayar tagihan per bulan,
///   PRIMARY KEY (recurringId, year, month)
///
/// Semua query di repository memakai parameter `?` (parameterized), tidak
/// pernah menyambung nilai ke string SQL.
class KasKuDatabase {
  KasKuDatabase._();

  /// Nama file versi lama (satu database untuk semua akun).
  static const String fileName = 'kasku.db';
  static const int version = 1;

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
  }
}

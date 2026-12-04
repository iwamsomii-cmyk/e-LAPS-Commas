import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Database moja ya app nzima (modules zote mbili zinatumia hii hii).
/// Meza za kila hatua zinaongezwa kwenye _onCreate na _onUpgrade.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const int _dbVersion = 4;
  static const String _dbName = 'ecommas.db';

  Database? _db;

  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final path = p.join(dir, _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await _createSettings(db);
    await _createUsers(db);
    await _createShares(db);
    await _createDaily(db);
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    if (oldV < 2) {
      await _createUsers(db); // Hatua ya 2
    }
    if (oldV < 3) {
      await _createShares(db); // Hatua ya 3
    }
    if (oldV < 4) {
      await _createDaily(db); // Hatua ya 6
    }
  }

  /// Hatua ya 3: wanahisa, miamala ya hisa, na historia ya mabadiliko.
  /// Hisa anazomiliki mtu ZINAHESABIWA kutoka kwenye miamala (hakuna kufuta;
  /// makosa yanarekebishwa kwa muamala mpya).
  Future<void> _createShares(Database db) async {
    await db.execute('''
      CREATE TABLE shareholders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        holder_type TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        notes TEXT,
        active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE share_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shareholder_id INTEGER NOT NULL,
        tx_type TEXT NOT NULL,
        shares INTEGER NOT NULL,
        price_per_share REAL NOT NULL,
        tx_date TEXT NOT NULL,
        counterparty_id INTEGER,
        note TEXT,
        created_by INTEGER,
        created_at TEXT NOT NULL,
        FOREIGN KEY (shareholder_id) REFERENCES shareholders (id)
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_tx_holder ON share_transactions (shareholder_id)');
    await db.execute('''
      CREATE TABLE audit_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER,
        username TEXT,
        action TEXT NOT NULL,
        entity TEXT NOT NULL,
        entity_id INTEGER,
        detail TEXT,
        created_at TEXT NOT NULL
      )
    ''');
  }

  /// Hatua ya 6: Manager Daily - matumizi, mapato na akiba za kila siku.
  /// entry_type: expense | revenue | saving. entry_date ni tarehe tu (saa 00:00).
  Future<void> _createDaily(Database db) async {
    await db.execute('''
      CREATE TABLE daily_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entry_type TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        description TEXT,
        entry_date TEXT NOT NULL,
        created_by INTEGER,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_daily_date ON daily_entries (entry_date)');
  }

  Future<void> _createSettings(Database db) async {
    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
    await db.insert('app_settings',
        {'key': 'created_at', 'value': DateTime.now().toIso8601String()});
  }

  Future<void> _createUsers(Database db) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE,
        full_name TEXT NOT NULL,
        password_hash TEXT NOT NULL,
        salt TEXT NOT NULL,
        role TEXT NOT NULL,
        active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows =
        await db.query('app_settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('app_settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}

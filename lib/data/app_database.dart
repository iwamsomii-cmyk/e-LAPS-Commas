import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Database moja ya app nzima (modules zote mbili zinatumia hii hii).
/// Meza za kila hatua zitaongezwa kwenye _onCreate / _onUpgrade.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const int _dbVersion = 1;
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
    // Hatua ya 1: mipangilio ya app tu.
    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
    await db.insert('app_settings',
        {'key': 'created_at', 'value': DateTime.now().toIso8601String()});
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    // Hatua zijazo zitaongeza migrations hapa bila kufuta data za zamani.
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

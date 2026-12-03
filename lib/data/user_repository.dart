import 'package:sqflite/sqflite.dart';

import '../models/app_user.dart';
import '../services/password_hasher.dart';
import 'app_database.dart';

class UserRepository {
  UserRepository._();
  static final UserRepository instance = UserRepository._();

  Future<Database> get _db => AppDatabase.instance.database;

  String _clean(String u) => u.trim().toLowerCase();

  Future<bool> hasAnyUser() async {
    final db = await _db;
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM users');
    return (r.first['c'] as int) > 0;
  }

  /// Inarudisha null kama username tayari ipo.
  Future<AppUser?> createUser({
    required String username,
    required String fullName,
    required String password,
    required UserRole role,
  }) async {
    final db = await _db;
    final salt = PasswordHasher.newSalt();
    try {
      final id = await db.insert('users', {
        'username': _clean(username),
        'full_name': fullName.trim(),
        'password_hash': PasswordHasher.hash(password, salt),
        'salt': salt,
        'role': role.name,
        'active': 1,
        'created_at': DateTime.now().toIso8601String(),
      });
      final rows = await db.query('users', where: 'id = ?', whereArgs: [id]);
      return AppUser.fromMap(rows.first);
    } on DatabaseException {
      return null;
    }
  }

  /// Inarudisha mtumiaji kama username na nywila ni sahihi na akaunti iko active.
  Future<AppUser?> authenticate(String username, String password) async {
    final db = await _db;
    final rows = await db.query('users',
        where: 'username = ? AND active = 1', whereArgs: [_clean(username)]);
    if (rows.isEmpty) return null;
    final row = rows.first;
    final ok = PasswordHasher.verify(
        password, row['salt'] as String, row['password_hash'] as String);
    return ok ? AppUser.fromMap(row) : null;
  }

  Future<List<AppUser>> listUsers() async {
    final db = await _db;
    final rows = await db.query('users', orderBy: 'full_name COLLATE NOCASE');
    return rows.map(AppUser.fromMap).toList();
  }

  Future<int> countActiveAdmins() async {
    final db = await _db;
    final r = await db.rawQuery(
        "SELECT COUNT(*) AS c FROM users WHERE role = 'admin' AND active = 1");
    return r.first['c'] as int;
  }

  Future<void> updateUser(int id,
      {required String fullName,
      required UserRole role,
      required bool active}) async {
    final db = await _db;
    await db.update(
        'users',
        {'full_name': fullName.trim(), 'role': role.name, 'active': active ? 1 : 0},
        where: 'id = ?',
        whereArgs: [id]);
  }

  Future<void> resetPassword(int id, String newPassword) async {
    final db = await _db;
    final salt = PasswordHasher.newSalt();
    await db.update(
        'users',
        {'password_hash': PasswordHasher.hash(newPassword, salt), 'salt': salt},
        where: 'id = ?',
        whereArgs: [id]);
  }
}

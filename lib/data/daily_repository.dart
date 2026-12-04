import 'package:sqflite/sqflite.dart';

import '../models/daily_entry.dart';
import '../services/session.dart';
import 'app_database.dart';

/// Hifadhi ya Manager Daily: matumizi, mapato na akiba.
class DailyRepository {
  DailyRepository._();
  static final DailyRepository instance = DailyRepository._();

  Future<Database> get _db => AppDatabase.instance.database;

  static String _day(DateTime d) =>
      DateTime(d.year, d.month, d.day).toIso8601String();

  Future<List<DailyEntry>> list(DateTime from, DateTime to) async {
    final db = await _db;
    final rows = await db.query(
      'daily_entries',
      where: 'entry_date >= ? AND entry_date <= ?',
      whereArgs: [_day(from), _day(to)],
      orderBy: 'entry_date DESC, id DESC',
    );
    return rows.map(DailyEntry.fromMap).toList();
  }

  Future<DailyTotals> totals(DateTime from, DateTime to) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT entry_type, COALESCE(SUM(amount),0) AS s
      FROM daily_entries
      WHERE entry_date >= ? AND entry_date <= ?
      GROUP BY entry_type
    ''', [_day(from), _day(to)]);
    double v(EntryType t) {
      for (final r in rows) {
        if (r['entry_type'] == t.name) return (r['s'] as num).toDouble();
      }
      return 0;
    }

    return DailyTotals(
        v(EntryType.revenue), v(EntryType.expense), v(EntryType.saving));
  }

  /// Matumizi yakiwa yamegawanywa kwa kundi (kubwa kwanza).
  Future<List<CategoryTotal>> expenseByCategory(
      DateTime from, DateTime to) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT category, SUM(amount) AS s
      FROM daily_entries
      WHERE entry_type = 'expense' AND entry_date >= ? AND entry_date <= ?
      GROUP BY category
      ORDER BY s DESC
    ''', [_day(from), _day(to)]);
    return rows
        .map((r) =>
            CategoryTotal(r['category'] as String, (r['s'] as num).toDouble()))
        .toList();
  }

  /// Makundi yaliyowahi kutumika kwa aina hii (yanayotumika sana kwanza).
  Future<List<String>> usedCategories(EntryType type) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT category, COUNT(*) AS c
      FROM daily_entries
      WHERE entry_type = ?
      GROUP BY category
      ORDER BY c DESC
    ''', [type.name]);
    return rows.map((r) => r['category'] as String).toList();
  }

  Future<int> add({
    required EntryType type,
    required double amount,
    required String category,
    required String description,
    required DateTime date,
  }) async {
    final db = await _db;
    final u = Session.instance.user;
    final id = await db.insert('daily_entries', {
      'entry_type': type.name,
      'amount': amount,
      'category': category.trim(),
      'description': description.trim(),
      'entry_date': _day(date),
      'created_by': u?.id,
      'created_at': DateTime.now().toIso8601String(),
    });
    await _audit(db, 'create', id,
        '${type.label}: ${category.trim()} $amount (${_day(date).substring(0, 10)})');
    return id;
  }

  Future<void> update(
    int id, {
    required EntryType type,
    required double amount,
    required String category,
    required String description,
    required DateTime date,
  }) async {
    final db = await _db;
    await db.update(
      'daily_entries',
      {
        'entry_type': type.name,
        'amount': amount,
        'category': category.trim(),
        'description': description.trim(),
        'entry_date': _day(date),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    await _audit(db, 'update', id,
        '${type.label}: ${category.trim()} $amount (${_day(date).substring(0, 10)})');
  }

  Future<void> delete(int id) async {
    final db = await _db;
    await db.delete('daily_entries', where: 'id = ?', whereArgs: [id]);
    await _audit(db, 'delete', id, 'Rekodi ya Manager Daily #$id imefutwa');
  }

  Future<void> _audit(
      DatabaseExecutor ex, String action, int? entityId, String detail) async {
    final u = Session.instance.user;
    await ex.insert('audit_log', {
      'user_id': u?.id,
      'username': u?.username,
      'action': action,
      'entity': 'daily_entry',
      'entity_id': entityId,
      'detail': detail,
      'created_at': DateTime.now().toIso8601String(),
    });
  }
}

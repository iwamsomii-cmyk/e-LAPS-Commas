import 'package:sqflite/sqflite.dart';

import '../models/shareholder.dart';
import '../services/session.dart';
import 'app_database.dart';

/// Matokeo ya kitendo: error == null maana kimefanikiwa.
class ShareResult {
  final String? error;
  const ShareResult.ok() : error = null;
  const ShareResult.fail(this.error);
  bool get ok => error == null;
}

class ShareRepository {
  ShareRepository._();
  static final ShareRepository instance = ShareRepository._();

  Future<Database> get _db => AppDatabase.instance.database;

  // ---------- Mipangilio / kanuni ----------

  Future<ShareRules> getRules() async {
    final d = AppDatabase.instance;
    const def = ShareRules.defaults;
    double dbl(String? v, double f) => double.tryParse(v ?? '') ?? f;
    int integer(String? v, int f) => int.tryParse(v ?? '') ?? f;
    return ShareRules(
      companyName: await d.getSetting('company_name') ?? def.companyName,
      pricePerShare: dbl(await d.getSetting('share_price'), def.pricePerShare),
      totalShares: integer(await d.getSetting('share_total'), def.totalShares),
      externalCap: integer(await d.getSetting('share_ext_cap'), def.externalCap),
      minInvestment:
          dbl(await d.getSetting('share_min_invest'), def.minInvestment),
    );
  }

  /// Kubadilisha kanuni kunahitaji sababu (inarekodiwa kwenye historia).
  Future<void> saveRules(ShareRules r, String reason) async {
    final d = AppDatabase.instance;
    final old = await getRules();
    await d.setSetting('company_name', r.companyName);
    await d.setSetting('share_price', r.pricePerShare.toString());
    await d.setSetting('share_total', r.totalShares.toString());
    await d.setSetting('share_ext_cap', r.externalCap.toString());
    await d.setSetting('share_min_invest', r.minInvestment.toString());
    final db = await _db;
    await _audit(
      db,
      'update',
      'rules',
      null,
      'Bei ${old.pricePerShare}->${r.pricePerShare}; '
          'jumla ${old.totalShares}->${r.totalShares}; '
          'kikomo cha nje ${old.externalCap}->${r.externalCap}; '
          'kiwango cha chini ${old.minInvestment}->${r.minInvestment}. '
          'Sababu: $reason',
    );
  }

  // ---------- Takwimu ----------

  Future<ShareStats> stats() async {
    final db = await _db;
    final issued = await db
        .rawQuery('SELECT COALESCE(SUM(shares),0) AS s FROM share_transactions');
    final ext = await db.rawQuery('''
      SELECT COALESCE(SUM(t.shares),0) AS s
      FROM share_transactions t
      JOIN shareholders h ON h.id = t.shareholder_id
      WHERE h.holder_type = 'external'
    ''');
    final holders = await db.rawQuery('''
      SELECT COUNT(*) AS c FROM (
        SELECT shareholder_id FROM share_transactions
        GROUP BY shareholder_id HAVING SUM(shares) > 0
      )
    ''');
    return ShareStats(
      (issued.first['s'] as num).toInt(),
      (ext.first['s'] as num).toInt(),
      (holders.first['c'] as num).toInt(),
    );
  }

  /// Mabadiliko ya kila mwezi: jumla (hisa mpya - zilizonunuliwa na kampuni)
  /// na hisa za wawekezaji wa nje (pamoja na uhamisho). Miezi isiyo na muamala haipo.
  Future<List<MonthlyChange>> monthlyChanges() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT substr(t.tx_date, 1, 7) AS m,
        SUM(CASE WHEN t.tx_type IN ('issue','buyback') THEN t.shares ELSE 0 END) AS total,
        SUM(CASE WHEN h.holder_type = 'external' THEN t.shares ELSE 0 END) AS ext
      FROM share_transactions t
      JOIN shareholders h ON h.id = t.shareholder_id
      GROUP BY m
      ORDER BY m
    ''');
    return rows
        .map((r) => MonthlyChange(
              r['m'] as String,
              (r['total'] as num).toInt(),
              (r['ext'] as num).toInt(),
            ))
        .toList();
  }

  // ---------- Wanahisa ----------

  Future<List<Shareholder>> listShareholders({bool includeInactive = true}) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT h.*, COALESCE(SUM(t.shares),0) AS held
      FROM shareholders h
      LEFT JOIN share_transactions t ON t.shareholder_id = h.id
      ${includeInactive ? '' : 'WHERE h.active = 1'}
      GROUP BY h.id
      ORDER BY held DESC, h.full_name COLLATE NOCASE
    ''');
    return rows.map(Shareholder.fromMap).toList();
  }

  Future<Shareholder?> getShareholder(int id) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT h.*, COALESCE(SUM(t.shares),0) AS held
      FROM shareholders h
      LEFT JOIN share_transactions t ON t.shareholder_id = h.id
      WHERE h.id = ?
      GROUP BY h.id
    ''', [id]);
    return rows.isEmpty ? null : Shareholder.fromMap(rows.first);
  }

  Future<int> addShareholder({
    required String fullName,
    required HolderType type,
    String phone = '',
    String email = '',
    String notes = '',
  }) async {
    final db = await _db;
    final id = await db.insert('shareholders', {
      'full_name': fullName.trim(),
      'holder_type': type.name,
      'phone': phone.trim(),
      'email': email.trim(),
      'notes': notes.trim(),
      'active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
    await _audit(db, 'create', 'shareholder', id,
        '${fullName.trim()} (${type.label})');
    return id;
  }

  /// Kubadilisha aina (mfano ndani -> nje) kunaathiri kikomo cha wawekezaji wa
  /// nje, kwa hiyo tunakagua kabla ya kuruhusu.
  Future<ShareResult> updateShareholder(
    int id, {
    required String fullName,
    required HolderType type,
    String phone = '',
    String email = '',
    String notes = '',
    required bool active,
  }) async {
    final db = await _db;
    final cur = await getShareholder(id);
    if (cur == null) return const ShareResult.fail('Mwanahisa hajapatikana.');

    if (!active && cur.shares > 0) {
      return const ShareResult.fail(
          'Huwezi kumzima mwanahisa mwenye hisa. Hamisha au nunua hisa zake kwanza.');
    }
    if (type == HolderType.external && cur.type != HolderType.external) {
      final rules = await getRules();
      final st = await stats();
      if (st.externalHeld + cur.shares > rules.externalCap) {
        return ShareResult.fail(
            'Kubadilisha kuwa mwekezaji wa nje kungezidisha kikomo cha hisa '
            '${_n(rules.externalCap)} za wawekezaji wa nje.');
      }
    }

    await db.update(
      'shareholders',
      {
        'full_name': fullName.trim(),
        'holder_type': type.name,
        'phone': phone.trim(),
        'email': email.trim(),
        'notes': notes.trim(),
        'active': active ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    await _audit(db, 'update', 'shareholder', id,
        'Kabla: ${cur.fullName} (${cur.type.label}); sasa: ${fullName.trim()} (${type.label}), active=$active');
    return const ShareResult.ok();
  }

  // ---------- Miamala ----------

  Future<List<ShareTx>> listTransactions(int shareholderId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT t.*, c.full_name AS counterparty_name
      FROM share_transactions t
      LEFT JOIN shareholders c ON c.id = t.counterparty_id
      WHERE t.shareholder_id = ?
      ORDER BY t.tx_date DESC, t.id DESC
    ''', [shareholderId]);
    return rows.map(ShareTx.fromMap).toList();
  }

  /// Hisa mpya (kutoa kwa mwanahisa / kununua zaidi).
  Future<ShareResult> issueShares({
    required int shareholderId,
    required int shares,
    required double price,
    required DateTime date,
    String note = '',
  }) async {
    if (shares <= 0) return const ShareResult.fail('Idadi ya hisa lazima iwe zaidi ya 0.');
    final db = await _db;
    final rules = await getRules();
    final holder = await getShareholder(shareholderId);
    if (holder == null || !holder.active) {
      return const ShareResult.fail('Mwanahisa hayupo au amezimwa.');
    }
    final st = await stats();

    if (st.issued + shares > rules.totalShares) {
      final left = rules.totalShares - st.issued;
      return ShareResult.fail(
          'Hisa zilizobaki ni ${_n(left)} tu (jumla iliyoidhinishwa ${_n(rules.totalShares)}).');
    }
    if (holder.type == HolderType.external) {
      if (shares * price < rules.minInvestment) {
        return ShareResult.fail(
            'Mwekezaji wa nje anahitaji angalau TZS ${_n(rules.minInvestment.round())} '
            '(hisa ${_n(rules.minExternalShares)}).');
      }
      if (st.externalHeld + shares > rules.externalCap) {
        final left = rules.externalCap - st.externalHeld;
        return ShareResult.fail(
            'Kikomo cha wawekezaji wa nje (${_n(rules.externalCap)}) kingezidiwa. '
            'Zilizobaki: ${_n(left < 0 ? 0 : left)}. Kuongeza kikomo, rekodi uamuzi mpya kwenye Mipangilio.');
      }
    }

    await db.transaction((txn) async {
      final id = await txn.insert('share_transactions', {
        'shareholder_id': shareholderId,
        'tx_type': TxType.issue.dbValue,
        'shares': shares,
        'price_per_share': price,
        'tx_date': _day(date),
        'note': note.trim(),
        'created_by': Session.instance.user?.id,
        'created_at': DateTime.now().toIso8601String(),
      });
      await _audit(txn, 'create', 'share_tx', id,
          '${holder.fullName}: +${_n(shares)} hisa @ TZS $price');
    });
    return const ShareResult.ok();
  }

  /// Kampuni inanunua hisa za mwanahisa (zinarudi kwenye hisa ambazo hazijatolewa).
  Future<ShareResult> buyback({
    required int shareholderId,
    required int shares,
    required double price,
    required DateTime date,
    String note = '',
  }) async {
    if (shares <= 0) return const ShareResult.fail('Idadi ya hisa lazima iwe zaidi ya 0.');
    final db = await _db;
    final holder = await getShareholder(shareholderId);
    if (holder == null) return const ShareResult.fail('Mwanahisa hajapatikana.');
    if (shares > holder.shares) {
      return ShareResult.fail('Ana hisa ${_n(holder.shares)} tu.');
    }
    await db.transaction((txn) async {
      final id = await txn.insert('share_transactions', {
        'shareholder_id': shareholderId,
        'tx_type': TxType.buyback.dbValue,
        'shares': -shares,
        'price_per_share': price,
        'tx_date': _day(date),
        'note': note.trim(),
        'created_by': Session.instance.user?.id,
        'created_at': DateTime.now().toIso8601String(),
      });
      await _audit(txn, 'create', 'share_tx', id,
          '${holder.fullName}: -${_n(shares)} hisa (kampuni imenunua) @ TZS $price');
    });
    return const ShareResult.ok();
  }

  /// Uhamisho kati ya wanahisa wawili: miamala miwili inaandikwa pamoja.
  Future<ShareResult> transfer({
    required int fromId,
    required int toId,
    required int shares,
    required double price,
    required DateTime date,
    String note = '',
  }) async {
    if (shares <= 0) return const ShareResult.fail('Idadi ya hisa lazima iwe zaidi ya 0.');
    if (fromId == toId) return const ShareResult.fail('Chagua wanahisa wawili tofauti.');
    final db = await _db;
    final from = await getShareholder(fromId);
    final to = await getShareholder(toId);
    if (from == null || to == null) return const ShareResult.fail('Mwanahisa hajapatikana.');
    if (!to.active) return const ShareResult.fail('Anayepokea amezimwa.');
    if (shares > from.shares) {
      return ShareResult.fail('${from.fullName} ana hisa ${_n(from.shares)} tu.');
    }

    final rules = await getRules();
    final st = await stats();
    final fromExt = from.type == HolderType.external;
    final toExt = to.type == HolderType.external;
    final delta = (toExt ? shares : 0) - (fromExt ? shares : 0);
    if (delta > 0 && st.externalHeld + delta > rules.externalCap) {
      return ShareResult.fail(
          'Uhamisho huu ungezidisha kikomo cha wawekezaji wa nje (${_n(rules.externalCap)}).');
    }
    if (toExt && (to.shares + shares) * price < rules.minInvestment) {
      return ShareResult.fail(
          'Mwekezaji wa nje anahitaji umiliki wa angalau TZS ${_n(rules.minInvestment.round())}.');
    }

    final now = DateTime.now().toIso8601String();
    final uid = Session.instance.user?.id;
    await db.transaction((txn) async {
      final outId = await txn.insert('share_transactions', {
        'shareholder_id': fromId,
        'tx_type': TxType.transferOut.dbValue,
        'shares': -shares,
        'price_per_share': price,
        'tx_date': _day(date),
        'counterparty_id': toId,
        'note': note.trim(),
        'created_by': uid,
        'created_at': now,
      });
      await txn.insert('share_transactions', {
        'shareholder_id': toId,
        'tx_type': TxType.transferIn.dbValue,
        'shares': shares,
        'price_per_share': price,
        'tx_date': _day(date),
        'counterparty_id': fromId,
        'note': note.trim(),
        'created_by': uid,
        'created_at': now,
      });
      await _audit(txn, 'create', 'share_tx', outId,
          'Uhamisho: ${from.fullName} -> ${to.fullName}, hisa ${_n(shares)} @ TZS $price');
    });
    return const ShareResult.ok();
  }

  // ---------- Historia ya mabadiliko ----------

  Future<void> _audit(DatabaseExecutor ex, String action, String entity,
      int? entityId, String detail) async {
    final u = Session.instance.user;
    await ex.insert('audit_log', {
      'user_id': u?.id,
      'username': u?.username,
      'action': action,
      'entity': entity,
      'entity_id': entityId,
      'detail': detail,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  static String _day(DateTime d) =>
      DateTime(d.year, d.month, d.day).toIso8601String();

  static String _n(int v) {
    final s = v.abs().toString();
    final b = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
}

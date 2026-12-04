import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../data/daily_repository.dart';
import '../models/daily_entry.dart';
import 'session.dart';

/// Ripoti ya Excel (.xlsx) ya Manager Daily: Muhtasari, Rekodi, Makundi.
/// Namba ni namba halisi, kwa hiyo unaweza kuzikokotoa Excel.
class DailyReportExcel {
  static String fileName(DateTime from, DateTime to) =>
      'Ripoti_ya_Daily_${_d(from)}_hadi_${_d(to)}.xlsx';

  static String _d(DateTime x) =>
      '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';

  static final CellStyle _head = CellStyle(
    bold: true,
    fontColorHex: ExcelColor.white,
    backgroundColorHex: ExcelColor.fromHexString('#FF0B5D3B'),
  );
  static final CellStyle _bold = CellStyle(bold: true);
  static final CellStyle _title = CellStyle(
      bold: true,
      fontSize: 16,
      fontColorHex: ExcelColor.fromHexString('#FF0B5D3B'));

  static void _put(Sheet s, int row, int col, CellValue v,
      [CellStyle? style]) {
    final c =
        s.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    c.value = v;
    if (style != null) c.cellStyle = style;
  }

  static void _headers(Sheet s, int row, List<String> names) {
    for (var i = 0; i < names.length; i++) {
      _put(s, row, i, TextCellValue(names[i]), _head);
    }
  }

  static Future<Uint8List> build(DateTime from, DateTime to) async {
    final repo = DailyRepository.instance;
    final totals = await repo.totals(from, to);
    final entries = await repo.list(from, to);
    final preparedBy = Session.instance.user?.fullName ?? '';

    final ex = Excel.createExcel();
    ex.rename('Sheet1', 'Muhtasari');
    final sum = ex['Muhtasari'];
    final rec = ex['Rekodi'];
    final cat = ex['Makundi'];

    // ---- Muhtasari ----
    _put(sum, 0, 0, TextCellValue('${AppInfo.moduleDaily} - Ripoti'), _title);
    _put(sum, 1, 0,
        TextCellValue('Kipindi: ${fmtDate(from)} - ${fmtDate(to)}'));
    _put(sum, 2, 0, TextCellValue('Tarehe ya ripoti: ${fmtDate(DateTime.now())}'));
    if (preparedBy.isNotEmpty) {
      _put(sum, 3, 0, TextCellValue('Imeandaliwa na: $preparedBy'));
    }
    _headers(sum, 5, ['Kipengele', 'Kiasi (TZS)']);
    final rows = <List<Object>>[
      ['Jumla ya mapato', totals.revenue],
      ['Jumla ya matumizi', totals.expense],
      ['Baki (mapato - matumizi)', totals.balance],
      ['Jumla ya akiba iliyowekwa', totals.saving],
    ];
    for (var i = 0; i < rows.length; i++) {
      _put(sum, 6 + i, 0, TextCellValue(rows[i][0] as String));
      _put(sum, 6 + i, 1, DoubleCellValue(rows[i][1] as double));
    }
    _put(sum, 10, 0, TextCellValue('Idadi ya rekodi'), _bold);
    _put(sum, 10, 1, IntCellValue(entries.length), _bold);
    sum.setColumnWidth(0, 32);
    sum.setColumnWidth(1, 20);

    // ---- Rekodi ----
    _headers(rec, 0, ['Tarehe', 'Aina', 'Kundi', 'Maelezo', 'Kiasi (TZS)']);
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      _put(rec, i + 1, 0, TextCellValue(fmtDate(e.date)));
      _put(rec, i + 1, 1, TextCellValue(e.type.label));
      _put(rec, i + 1, 2, TextCellValue(e.category));
      _put(rec, i + 1, 3, TextCellValue(e.description));
      _put(rec, i + 1, 4, DoubleCellValue(e.amount));
    }
    rec.setColumnWidth(0, 14);
    rec.setColumnWidth(1, 14);
    rec.setColumnWidth(2, 22);
    rec.setColumnWidth(3, 36);
    rec.setColumnWidth(4, 18);

    // ---- Makundi ----
    _headers(cat, 0, ['Aina', 'Kundi', 'Jumla (TZS)']);
    var r = 1;
    for (final t in EntryType.values) {
      final m = <String, double>{};
      for (final e in entries.where((e) => e.type == t)) {
        m[e.category] = (m[e.category] ?? 0) + e.amount;
      }
      final sorted = m.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final e in sorted) {
        _put(cat, r, 0, TextCellValue(t.label));
        _put(cat, r, 1, TextCellValue(e.key));
        _put(cat, r, 2, DoubleCellValue(e.value));
        r++;
      }
    }
    cat.setColumnWidth(0, 14);
    cat.setColumnWidth(1, 26);
    cat.setColumnWidth(2, 18);

    final bytes = ex.encode();
    if (bytes == null) {
      throw StateError('Imeshindwa kutengeneza faili la Excel (${AppInfo.name}).');
    }
    return Uint8List.fromList(bytes);
  }
}

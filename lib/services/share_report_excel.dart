import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../data/share_repository.dart';
import '../models/shareholder.dart';
import 'session.dart';
import 'share_analysis.dart';

/// Ripoti ya Excel (.xlsx) yenye sheet nne: Muhtasari, Wanahisa, Aina, Mwenendo.
/// Namba zimeandikwa kama namba halisi, kwa hiyo unaweza kuzihariri/kuzikokotoa Excel.
class ShareReportExcel {
  static String fileName() {
    final n = DateTime.now();
    final d =
        '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    return 'Ripoti_ya_Hisa_$d.xlsx';
  }

  static final CellStyle _head = CellStyle(
    bold: true,
    fontColorHex: ExcelColor.white,
    backgroundColorHex: ExcelColor.fromHexString('#FF0B5D3B'),
  );
  static final CellStyle _bold = CellStyle(bold: true);
  static final CellStyle _title =
      CellStyle(bold: true, fontSize: 16, fontColorHex: ExcelColor.fromHexString('#FF0B5D3B'));

  static void _put(Sheet s, int row, int col, CellValue v, [CellStyle? style]) {
    final c = s.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    c.value = v;
    if (style != null) c.cellStyle = style;
  }

  static void _headers(Sheet s, int row, List<String> names) {
    for (var i = 0; i < names.length; i++) {
      _put(s, row, i, TextCellValue(names[i]), _head);
    }
  }

  static Future<Uint8List> build() async {
    final repo = ShareRepository.instance;
    final rules = await repo.getRules();
    final stats = await repo.stats();
    final holders =
        (await repo.listShareholders()).where((h) => h.shares > 0).toList();
    final changes = await repo.monthlyChanges();

    final issued = ShareAnalysis.issuedOf(holders);
    final conc = ShareAnalysis.concentration(holders);
    final slices = ShareAnalysis.byType(holders);
    final trend = ShareAnalysis.trend(changes);
    final now = DateTime.now();
    final cur = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final f = ShareAnalysis.forecast(
      changes: changes,
      currentMonth: cur,
      issued: stats.issued,
      externalHeld: stats.externalHeld,
      rules: rules,
    );
    final preparedBy = Session.instance.user?.fullName ?? '';

    String monthsText(int? m) {
      if (m == null) return 'Haitafikiwa kwa kasi ya sasa';
      if (m == 0) return 'Tayari imefikiwa';
      return 'Takriban miezi $m';
    }

    double r2(double v) => double.parse(v.toStringAsFixed(2));

    final ex = Excel.createExcel();
    ex.rename('Sheet1', 'Muhtasari');
    final sum = ex['Muhtasari'];
    final hs = ex['Wanahisa'];
    final ty = ex['Aina'];
    final tr = ex['Mwenendo'];

    // ---- Muhtasari ----
    _put(sum, 0, 0, TextCellValue(rules.companyName), _title);
    _put(sum, 1, 0, TextCellValue('RIPOTI YA UCHAMBUZI WA HISA'), _bold);
    _put(sum, 2, 0, TextCellValue('Tarehe: ${fmtDate(now)}'
        '${preparedBy.isEmpty ? '' : '   Imeandaliwa na: $preparedBy'}'));
    final rows = <List<CellValue>>[
      [TextCellValue('Hisa zilizoidhinishwa'), IntCellValue(rules.totalShares)],
      [TextCellValue('Hisa zilizotolewa'), IntCellValue(stats.issued)],
      [TextCellValue('Hisa zilizobaki'), IntCellValue(rules.totalShares - stats.issued)],
      [TextCellValue('Bei kwa hisa (TZS)'), DoubleCellValue(rules.pricePerShare)],
      [
        TextCellValue('Thamani ya hisa zilizotolewa (TZS)'),
        DoubleCellValue(stats.issued * rules.pricePerShare)
      ],
      [TextCellValue('Wanahisa wenye hisa'), IntCellValue(stats.holders)],
      [TextCellValue('Hisa za wawekezaji wa nje'), IntCellValue(stats.externalHeld)],
      [TextCellValue('Kikomo cha wawekezaji wa nje'), IntCellValue(rules.externalCap)],
      [
        TextCellValue('Mwenye hisa nyingi zaidi (%)'),
        DoubleCellValue(r2(conc.top1Pct))
      ],
      [
        TextCellValue('Watatu wakubwa kwa pamoja (%)'),
        DoubleCellValue(r2(conc.top3Pct))
      ],
      [
        TextCellValue('Mkusanyiko (HHI)'),
        TextCellValue('${fmtInt(conc.hhi.round())} - ${conc.level}')
      ],
    ];
    var r = 4;
    for (final row in rows) {
      _put(sum, r, 0, row[0], _bold);
      _put(sum, r, 1, row[1]);
      r++;
    }
    r++;
    _put(sum, r++, 0, TextCellValue('Tafsiri'), _bold);
    _put(sum, r++, 0,
        TextCellValue(issued == 0
            ? 'Hakuna data ya kuchambua.'
            : ShareAnalysis.interpretOwnership(conc, issued, stats, rules)));
    r++;
    _put(sum, r++, 0, TextCellValue('Utabiri'), _bold);
    if (f.avgMonthlyTotal != null) {
      _put(sum, r, 0, TextCellValue('Wastani wa ongezeko kwa mwezi (hisa)'));
      _put(sum, r++, 1, IntCellValue(f.avgMonthlyTotal!.round()));
      _put(sum, r, 0, TextCellValue('Hisa zote zilizoidhinishwa'));
      _put(sum, r++, 1, TextCellValue(monthsText(f.monthsToTotal)));
      _put(sum, r, 0, TextCellValue('Kikomo cha wawekezaji wa nje'));
      _put(sum, r++, 1, TextCellValue(monthsText(f.monthsToExternalCap)));
    }
    _put(sum, r, 0, TextCellValue(f.note));
    sum.setColumnWidth(0, 44);
    sum.setColumnWidth(1, 30);

    // ---- Wanahisa ----
    _headers(hs, 0, ['#', 'Mwanahisa', 'Aina', 'Hisa', 'Asilimia (%)', 'Thamani (TZS)']);
    for (var i = 0; i < holders.length; i++) {
      final h = holders[i];
      _put(hs, i + 1, 0, IntCellValue(i + 1));
      _put(hs, i + 1, 1, TextCellValue(h.fullName));
      _put(hs, i + 1, 2, TextCellValue(h.type.label));
      _put(hs, i + 1, 3, IntCellValue(h.shares));
      _put(hs, i + 1, 4, DoubleCellValue(r2(h.shares * 100 / issued)));
      _put(hs, i + 1, 5, DoubleCellValue(h.shares * rules.pricePerShare));
    }
    if (holders.isNotEmpty) {
      final t = holders.length + 1;
      _put(hs, t, 1, TextCellValue('JUMLA'), _bold);
      _put(hs, t, 3, IntCellValue(issued), _bold);
      _put(hs, t, 4, DoubleCellValue(100), _bold);
      _put(hs, t, 5, DoubleCellValue(issued * rules.pricePerShare), _bold);
    }
    hs.setColumnWidth(0, 6);
    hs.setColumnWidth(1, 30);
    hs.setColumnWidth(2, 22);
    hs.setColumnWidth(3, 14);
    hs.setColumnWidth(4, 14);
    hs.setColumnWidth(5, 18);

    // ---- Aina ----
    _headers(ty, 0, ['Aina', 'Hisa', 'Asilimia (%)']);
    for (var i = 0; i < slices.length; i++) {
      _put(ty, i + 1, 0, TextCellValue(slices[i].type.label));
      _put(ty, i + 1, 1, IntCellValue(slices[i].shares));
      _put(ty, i + 1, 2, DoubleCellValue(r2(slices[i].pct)));
    }
    ty.setColumnWidth(0, 26);
    ty.setColumnWidth(1, 14);
    ty.setColumnWidth(2, 14);

    // ---- Mwenendo ----
    _headers(tr, 0, ['Mwezi', 'Mabadiliko ya hisa', 'Jumla ya hisa']);
    for (var i = 0; i < changes.length; i++) {
      _put(tr, i + 1, 0, TextCellValue(changes[i].month));
      _put(tr, i + 1, 1, IntCellValue(changes[i].totalNet));
      _put(tr, i + 1, 2, IntCellValue(trend[i].cumulative));
    }
    tr.setColumnWidth(0, 14);
    tr.setColumnWidth(1, 22);
    tr.setColumnWidth(2, 18);

    final bytes = ex.encode();
    if (bytes == null) {
      throw StateError('Imeshindwa kutengeneza faili la Excel (${AppInfo.name}).');
    }
    return Uint8List.fromList(bytes);
  }
}

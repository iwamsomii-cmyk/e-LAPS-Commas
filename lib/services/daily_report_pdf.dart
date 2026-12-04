import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/app_info.dart';
import '../core/format.dart';
import '../data/daily_repository.dart';
import '../data/share_repository.dart';
import '../models/daily_entry.dart';
import 'session.dart';

/// Ripoti ya PDF ya Manager Daily kwa kipindi kilichochaguliwa (A4).
class DailyReportPdf {
  static const _green = PdfColor.fromInt(0xFF0B5D3B);
  static const _grey = PdfColors.grey700;

  static String fileName(DateTime from, DateTime to) =>
      'Ripoti_ya_Daily_${_d(from)}_hadi_${_d(to)}.pdf';

  static String _d(DateTime x) =>
      '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';

  static Future<Uint8List> build(DateTime from, DateTime to) async {
    final repo = DailyRepository.instance;
    final totals = await repo.totals(from, to);
    final entries = await repo.list(from, to);
    final company = (await ShareRepository.instance.getRules()).companyName;
    final preparedBy = Session.instance.user?.fullName ?? '';

    // Jumla kwa kundi, kwa kila aina.
    Map<String, double> byCat(EntryType t) {
      final m = <String, double>{};
      for (final e in entries.where((e) => e.type == t)) {
        m[e.category] = (m[e.category] ?? 0) + e.amount;
      }
      final sorted = m.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return {for (final e in sorted) e.key: e.value};
    }

    pw.Widget h2(String t) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
          child: pw.Text(t,
              style: pw.TextStyle(
                  fontSize: 13, fontWeight: pw.FontWeight.bold, color: _green)),
        );

    pw.Widget table(List<String> headers, List<List<String>> rows,
        {Map<int, pw.Alignment>? align}) {
      return pw.TableHelper.fromTextArray(
        headers: headers,
        data: rows,
        headerStyle: pw.TextStyle(
            fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: _green),
        cellStyle: const pw.TextStyle(fontSize: 9),
        cellAlignments: align,
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
        oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
      );
    }

    pw.Widget kv(String k, String v) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Row(children: [
            pw.SizedBox(
                width: 210,
                child: pw.Text(k, style: const pw.TextStyle(fontSize: 10))),
            pw.Text(v,
                style:
                    pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          ]),
        );

    pw.Widget signature(String label) => pw.Expanded(
          child: pw.Column(children: [
            pw.SizedBox(height: 36),
            pw.Container(height: 0.7, color: PdfColors.grey800),
            pw.SizedBox(height: 4),
            pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
          ]),
        );

    final right = {
      0: pw.Alignment.centerLeft,
      1: pw.Alignment.centerRight,
    };

    pw.Widget catSection(String title, EntryType t) {
      final m = byCat(t);
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          h2(title),
          if (m.isEmpty)
            pw.Text('Hakuna rekodi.', style: const pw.TextStyle(fontSize: 10))
          else
            table(
              ['Kundi', 'Jumla (TZS)'],
              [for (final e in m.entries) [e.key, fmtTzs(e.value)]],
              align: right,
            ),
        ],
      );
    }

    final doc = pw.Document(
      title: 'Ripoti ya Manager Daily - $company',
      author: preparedBy,
      creator: AppInfo.name,
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 40, 40, 44),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('${AppInfo.name} v${AppInfo.version}',
                style: const pw.TextStyle(fontSize: 8, color: _grey)),
            pw.Text('Ukurasa ${ctx.pageNumber} / ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: _grey)),
          ],
        ),
        build: (ctx) => [
          pw.Text(company,
              style: pw.TextStyle(
                  fontSize: 20, fontWeight: pw.FontWeight.bold, color: _green)),
          pw.Text('RIPOTI YA MATUMIZI, MAPATO NA AKIBA',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(
              'Kipindi: ${fmtDate(from)} - ${fmtDate(to)}    '
              'Tarehe ya ripoti: ${fmtDate(DateTime.now())}'
              '${preparedBy.isEmpty ? '' : '    Imeandaliwa na: $preparedBy'}',
              style: const pw.TextStyle(fontSize: 9, color: _grey)),
          pw.Divider(color: _green, thickness: 1.2),
          h2('1. Muhtasari'),
          kv('Jumla ya mapato', fmtTzs(totals.revenue)),
          kv('Jumla ya matumizi', fmtTzs(totals.expense)),
          kv('Baki (mapato - matumizi)', fmtTzs(totals.balance)),
          kv('Jumla ya akiba iliyowekwa', fmtTzs(totals.saving)),
          kv('Idadi ya rekodi', fmtInt(entries.length)),
          catSection('2. Matumizi kwa kundi', EntryType.expense),
          catSection('3. Mapato kwa kundi', EntryType.revenue),
          catSection('4. Akiba kwa kundi', EntryType.saving),
          h2('5. Rekodi zote'),
          if (entries.isEmpty)
            pw.Text('Hakuna rekodi kwenye kipindi hiki.',
                style: const pw.TextStyle(fontSize: 10))
          else
            table(
              ['Tarehe', 'Aina', 'Kundi', 'Maelezo', 'Kiasi (TZS)'],
              [
                for (final e in entries)
                  [
                    fmtDate(e.date),
                    e.type.label,
                    e.category,
                    e.description,
                    fmtInt(e.amount.round()),
                  ],
              ],
              align: {4: pw.Alignment.centerRight},
            ),
          pw.SizedBox(height: 24),
          pw.Row(children: [
            signature('Imeandaliwa na'),
            pw.SizedBox(width: 30),
            signature('Imekaguliwa na'),
            pw.SizedBox(width: 30),
            signature('Tarehe'),
          ]),
        ],
      ),
    );

    return doc.save();
  }
}

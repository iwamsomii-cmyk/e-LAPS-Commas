import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/app_info.dart';
import '../core/format.dart';
import '../data/share_repository.dart';
import '../models/shareholder.dart';
import 'session.dart';
import 'share_analysis.dart';

/// Ripoti ya PDF ya uchambuzi wa hisa (A4, tayari kuchapishwa).
/// Inatumia fonti za kawaida za PDF, kwa hiyo inafanya kazi offline.
class ShareReportPdf {
  static const _green = PdfColor.fromInt(0xFF0B5D3B);
  static const _grey = PdfColors.grey700;

  static String fileName() {
    final n = DateTime.now();
    final d = '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    return 'Ripoti_ya_Hisa_$d.pdf';
  }

  static Future<Uint8List> build() async {
    final repo = ShareRepository.instance;
    final rules = await repo.getRules();
    final stats = await repo.stats();
    final holders = (await repo.listShareholders())
        .where((h) => h.shares > 0)
        .toList();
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
                style: pw.TextStyle(
                    fontSize: 10, fontWeight: pw.FontWeight.bold)),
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
      3: pw.Alignment.centerRight,
      4: pw.Alignment.centerRight,
      5: pw.Alignment.centerRight,
    };

    final doc = pw.Document(
      title: 'Ripoti ya Hisa - ${rules.companyName}',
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
          pw.Text(rules.companyName,
              style: pw.TextStyle(
                  fontSize: 20, fontWeight: pw.FontWeight.bold, color: _green)),
          pw.Text('RIPOTI YA UCHAMBUZI WA HISA',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(
              'Tarehe: ${fmtDate(now)}'
              '${preparedBy.isEmpty ? '' : '    Imeandaliwa na: $preparedBy'}',
              style: const pw.TextStyle(fontSize: 9, color: _grey)),
          pw.Divider(color: _green, thickness: 1.2),

          h2('1. Muhtasari'),
          kv('Hisa zilizoidhinishwa', fmtInt(rules.totalShares)),
          kv('Hisa zilizotolewa', fmtInt(stats.issued)),
          kv('Hisa zilizobaki', fmtInt(rules.totalShares - stats.issued)),
          kv('Bei kwa hisa', fmtTzs(rules.pricePerShare)),
          kv('Thamani ya hisa zilizotolewa',
              fmtTzs(stats.issued * rules.pricePerShare)),
          kv('Wanahisa wenye hisa', fmtInt(stats.holders)),
          kv('Wawekezaji wa nje (hisa / kikomo)',
              '${fmtInt(stats.externalHeld)} / ${fmtInt(rules.externalCap)}'),

          h2('2. Rejista ya wanahisa'),
          if (holders.isEmpty)
            pw.Text('Bado hakuna hisa zilizotolewa.',
                style: const pw.TextStyle(fontSize: 10))
          else
            table(
              ['#', 'Mwanahisa', 'Aina', 'Hisa', 'Asilimia', 'Thamani (TZS)'],
              [
                for (var i = 0; i < holders.length; i++)
                  [
                    '${i + 1}',
                    holders[i].fullName,
                    holders[i].type.label,
                    fmtInt(holders[i].shares),
                    fmtPct(double.parse(
                        (holders[i].shares * 100 / issued).toStringAsFixed(2))),
                    fmtInt((holders[i].shares * rules.pricePerShare).round()),
                  ],
                [
                  '',
                  'JUMLA',
                  '',
                  fmtInt(issued),
                  '100%',
                  fmtInt((issued * rules.pricePerShare).round()),
                ],
              ],
              align: right,
            ),

          h2('3. Mgawanyo kwa aina'),
          table(
            ['Aina', 'Hisa', 'Asilimia'],
            [
              for (final s in slices)
                [
                  s.type.label,
                  fmtInt(s.shares),
                  fmtPct(double.parse(s.pct.toStringAsFixed(2))),
                ],
            ],
            align: {
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
            },
          ),

          h2('4. Uchambuzi wa umiliki'),
          if (issued == 0)
            pw.Text('Hakuna data ya kuchambua.',
                style: const pw.TextStyle(fontSize: 10))
          else ...[
            kv('Mwenye hisa nyingi zaidi',
                fmtPct(double.parse(conc.top1Pct.toStringAsFixed(2)))),
            kv('Watatu wakubwa kwa pamoja',
                fmtPct(double.parse(conc.top3Pct.toStringAsFixed(2)))),
            kv('Mkusanyiko (HHI)', '${fmtInt(conc.hhi.round())} - ${conc.level}'),
            pw.SizedBox(height: 6),
            pw.Text(
                ShareAnalysis.interpretOwnership(conc, issued, stats, rules),
                style: const pw.TextStyle(fontSize: 10, lineSpacing: 2)),
          ],

          h2('5. Mwenendo na utabiri'),
          if (trend.isEmpty)
            pw.Text('Hakuna miamala bado.',
                style: const pw.TextStyle(fontSize: 10))
          else
            table(
              ['Mwezi', 'Mabadiliko ya hisa', 'Jumla ya hisa'],
              [
                for (var i = 0; i < changes.length; i++)
                  [
                    changes[i].month,
                    '${changes[i].totalNet >= 0 ? '+' : ''}${fmtInt(changes[i].totalNet)}',
                    fmtInt(trend[i].cumulative),
                  ],
              ],
              align: {
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
              },
            ),
          pw.SizedBox(height: 8),
          if (f.avgMonthlyTotal != null) ...[
            kv('Wastani wa ongezeko kwa mwezi',
                '${fmtInt(f.avgMonthlyTotal!.round())} hisa'),
            kv('Hisa zote zilizoidhinishwa', monthsText(f.monthsToTotal)),
            kv('Kikomo cha wawekezaji wa nje', monthsText(f.monthsToExternalCap)),
            pw.SizedBox(height: 4),
          ],
          pw.Text(f.note,
              style: const pw.TextStyle(fontSize: 9, color: _grey)),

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

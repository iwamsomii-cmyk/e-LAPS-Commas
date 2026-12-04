import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/app_info.dart';
import '../core/format.dart';
import '../data/share_repository.dart';
import '../models/shareholder.dart';
import 'session.dart';
import 'share_analysis.dart';

/// Ripoti ya PowerPoint (.pptx), slaidi 16:9.
/// Inachukua kiolezo tupu (assets/templates/report_base.pptx) na kuongeza slaidi
/// kwa kuandika XML moja kwa moja, kisha kufunga zip. Inafanya kazi offline.
/// (Mantiki hii ilijaribiwa na kukaguliwa kwa mfano wa Python kabla ya kuandikwa hapa.)
class ShareReportPptx {
  static const String _templateAsset = 'assets/templates/report_base.pptx';

  static const int _w = 12192000;
  static const int _h = 6858000;
  static const int _m = 457200;
  static const int _cw = _w - 2 * _m;
  static const int _rowH = 380000;
  static const String _green = '0B5D3B';
  static const String _grey = '666666';

  static const String _ns =
      'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
      'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"';

  static String fileName() {
    final n = DateTime.now();
    final d =
        '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    return 'Ripoti_ya_Hisa_$d.pptx';
  }

  // ---------------------------------------------------------------- XML

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static String _para(
    String text, {
    int size = 1800,
    bool bold = false,
    String color = '000000',
    String algn = 'l',
    int before = 0,
  }) {
    final spc =
        before > 0 ? '<a:spcBef><a:spcPts val="$before"/></a:spcBef>' : '';
    final b = bold ? ' b="1"' : '';
    return '<a:p><a:pPr algn="$algn">$spc</a:pPr>'
        '<a:r><a:rPr lang="sw-TZ" sz="$size"$b dirty="0">'
        '<a:solidFill><a:srgbClr val="$color"/></a:solidFill></a:rPr>'
        '<a:t>${_esc(text)}</a:t></a:r></a:p>';
  }

  static String _textBox(int id, String name, int x, int y, int w, int h,
      List<String> paras,
      {String anchor = 't'}) {
    return '<p:sp><p:nvSpPr><p:cNvPr id="$id" name="${_esc(name)}"/>'
        '<p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>'
        '<p:spPr><a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$w" cy="$h"/></a:xfrm>'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/></p:spPr>'
        '<p:txBody><a:bodyPr wrap="square" lIns="91440" tIns="45720" rIns="91440" '
        'bIns="45720" anchor="$anchor"><a:normAutofit/></a:bodyPr><a:lstStyle/>'
        '${paras.join()}</p:txBody></p:sp>';
  }

  static String _rect(int id, String name, int x, int y, int w, int h,
      String fill) {
    return '<p:sp><p:nvSpPr><p:cNvPr id="$id" name="${_esc(name)}"/>'
        '<p:cNvSpPr/><p:nvPr/></p:nvSpPr>'
        '<p:spPr><a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$w" cy="$h"/></a:xfrm>'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>'
        '<a:solidFill><a:srgbClr val="$fill"/></a:solidFill>'
        '<a:ln><a:noFill/></a:ln></p:spPr>'
        '<p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:endParaRPr lang="en-US"/></a:p>'
        '</p:txBody></p:sp>';
  }

  static String _cell(String text, int size, bool bold, String color,
      String fill, String algn) {
    return '<a:tc><a:txBody><a:bodyPr/><a:lstStyle/>'
        '${_para(text, size: size, bold: bold, color: color, algn: algn)}'
        '</a:txBody>'
        '<a:tcPr marL="91440" marR="91440" marT="45720" marB="45720" anchor="ctr">'
        '<a:lnB w="6350"><a:solidFill><a:srgbClr val="BFBFBF"/></a:solidFill></a:lnB>'
        '<a:solidFill><a:srgbClr val="$fill"/></a:solidFill></a:tcPr></a:tc>';
  }

  static String _table(
    int id,
    String name,
    int x,
    int y,
    List<int> colW,
    List<String>? header,
    List<List<String>> rows, {
    Set<int> rightCols = const {},
    bool boldLast = false,
  }) {
    final totalW = colW.fold<int>(0, (a, b) => a + b);
    final nRows = rows.length + (header != null ? 1 : 0);
    final grid = colW.map((w) => '<a:gridCol w="$w"/>').join();
    final trs = StringBuffer();
    if (header != null) {
      final cells = StringBuffer();
      for (var c = 0; c < header.length; c++) {
        cells.write(_cell(header[c], 1400, true, 'FFFFFF', _green,
            rightCols.contains(c) ? 'r' : 'l'));
      }
      trs.write('<a:tr h="$_rowH">$cells</a:tr>');
    }
    for (var r = 0; r < rows.length; r++) {
      final last = boldLast && r == rows.length - 1;
      final fill = last ? 'E8F1EC' : (r % 2 == 1 ? 'F5F5F5' : 'FFFFFF');
      final cells = StringBuffer();
      for (var c = 0; c < rows[r].length; c++) {
        cells.write(_cell(rows[r][c], 1400, last, '000000', fill,
            rightCols.contains(c) ? 'r' : 'l'));
      }
      trs.write('<a:tr h="$_rowH">$cells</a:tr>');
    }
    return '<p:graphicFrame><p:nvGraphicFramePr>'
        '<p:cNvPr id="$id" name="${_esc(name)}"/>'
        '<p:cNvGraphicFramePr><a:graphicFrameLocks noGrp="1"/></p:cNvGraphicFramePr>'
        '<p:nvPr/></p:nvGraphicFramePr>'
        '<p:xfrm><a:off x="$x" y="$y"/><a:ext cx="$totalW" cy="${_rowH * nRows}"/></p:xfrm>'
        '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/table">'
        '<a:tbl><a:tblPr firstRow="1" bandRow="1"/><a:tblGrid>$grid</a:tblGrid>$trs</a:tbl>'
        '</a:graphicData></a:graphic></p:graphicFrame>';
  }

  static String _slideXml(List<String> shapes) {
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<p:sld $_ns><p:cSld><p:spTree>'
        '<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>'
        '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/>'
        '<a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>'
        '${shapes.join()}</p:spTree></p:cSld>'
        '<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>';
  }

  static String _contentSlide(String title, List<String> body, String footer,
      int num, int total) {
    final shapes = <String>[
      _rect(2, 'Title bar', 0, 0, _w, 914400, _green),
      _textBox(3, 'Title', _m, 150000, _cw, 614400,
          [_para(title, size: 2800, bold: true, color: 'FFFFFF')],
          anchor: 'ctr'),
      ...body,
      _textBox(90, 'Footer', _m, 6420000, _cw - 1500000, 320000,
          [_para(footer, size: 1000, color: _grey)],
          anchor: 'ctr'),
      _textBox(91, 'Page', _w - _m - 1500000, 6420000, 1500000, 320000,
          [_para('$num / $total', size: 1000, color: _grey, algn: 'r')],
          anchor: 'ctr'),
    ];
    return _slideXml(shapes);
  }

  // ------------------------------------------------------------- Ripoti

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
    final footer = '${AppInfo.name} v${AppInfo.version}';

    String monthsText(int? m) {
      if (m == null) return 'Haitafikiwa kwa kasi ya sasa';
      if (m == 0) return 'Tayari imefikiwa';
      return 'Takriban miezi $m';
    }

    String pct(double v) => fmtPct(double.parse(v.toStringAsFixed(2)));

    final summaryRows = <List<String>>[
      ['Hisa zilizoidhinishwa', fmtInt(rules.totalShares)],
      ['Hisa zilizotolewa', fmtInt(stats.issued)],
      ['Hisa zilizobaki', fmtInt(rules.totalShares - stats.issued)],
      ['Bei kwa hisa', fmtTzs(rules.pricePerShare)],
      ['Thamani ya hisa zilizotolewa', fmtTzs(stats.issued * rules.pricePerShare)],
      ['Wanahisa wenye hisa', fmtInt(stats.holders)],
      [
        'Wawekezaji wa nje (hisa / kikomo)',
        '${fmtInt(stats.externalHeld)} / ${fmtInt(rules.externalCap)}'
      ],
    ];

    final holderRows = <List<String>>[
      for (var i = 0; i < holders.length; i++)
        [
          '${i + 1}',
          holders[i].fullName,
          holders[i].type.label,
          fmtInt(holders[i].shares),
          pct(holders[i].shares * 100 / issued),
          fmtInt((holders[i].shares * rules.pricePerShare).round()),
        ],
    ];
    if (holders.isNotEmpty) {
      holderRows.add([
        '',
        'JUMLA',
        '',
        fmtInt(issued),
        '100%',
        fmtInt((issued * rules.pricePerShare).round()),
      ]);
    }

    final typeRows = <List<String>>[
      for (final s in slices) [s.type.label, fmtInt(s.shares), pct(s.pct)],
    ];

    final concLines = issued == 0
        ? <String>['Hakuna data ya kuchambua.']
        : <String>[
            'Mwenye hisa nyingi zaidi: ${pct(conc.top1Pct)}',
            'Watatu wakubwa kwa pamoja: ${pct(conc.top3Pct)}',
            'Mkusanyiko (HHI ${fmtInt(conc.hhi.round())}): ${conc.level}',
          ];
    final tafsiri = issued == 0
        ? ''
        : ShareAnalysis.interpretOwnership(conc, issued, stats, rules);

    // Miezi 8 ya mwisho tu ili jedwali litoshe kwenye slaidi.
    final start = changes.length > 8 ? changes.length - 8 : 0;
    final trendRows = <List<String>>[
      for (var i = start; i < changes.length; i++)
        [
          changes[i].month,
          '${changes[i].totalNet >= 0 ? '+' : ''}${fmtInt(changes[i].totalNet)}',
          fmtInt(trend[i].cumulative),
        ],
    ];
    final forecastLines = <String>[
      if (f.avgMonthlyTotal != null) ...[
        'Wastani wa ongezeko kwa mwezi: ${fmtInt(f.avgMonthlyTotal!.round())} hisa',
        'Hisa zote zilizoidhinishwa: ${monthsText(f.monthsToTotal)}',
        'Kikomo cha wawekezaji wa nje: ${monthsText(f.monthsToExternalCap)}',
      ],
    ];
    final trendNote =
        '${start > 0 ? 'Inaonyesha miezi 8 ya mwisho. ' : ''}${f.note}';

    // ---- Panga kurasa ----
    const perPage = 8;
    final chunks = <List<List<String>>>[];
    for (var i = 0; i < holderRows.length; i += perPage) {
      final end = i + perPage > holderRows.length ? holderRows.length : i + perPage;
      chunks.add(holderRows.sublist(i, end));
    }
    if (chunks.isEmpty) chunks.add(<List<String>>[]);

    final pages = <String>['title', 'summary'];
    for (var c = 0; c < chunks.length; c++) {
      pages.add('holders:$c');
    }
    pages.addAll(['types', 'trend']);
    final total = pages.length;

    final slides = <String>[];
    for (var idx = 1; idx <= total; idx++) {
      final kind = pages[idx - 1];
      if (kind == 'title') {
        slides.add(_slideXml([
          _rect(2, 'Background', 0, 0, _w, _h, _green),
          _rect(3, 'Accent', _m, 3300000, 2400000, 45720, 'C9A227'),
          _textBox(4, 'Company', _m, 1700000, _cw, 1000000,
              [_para(rules.companyName, size: 4400, bold: true, color: 'FFFFFF')],
              anchor: 'b'),
          _textBox(5, 'Subtitle', _m, 2600000, _cw, 600000,
              [_para('RIPOTI YA UCHAMBUZI WA HISA', size: 2400, color: 'FFFFFF')]),
          _textBox(6, 'Meta', _m, 3500000, _cw, 1000000, [
            _para('Tarehe: ${fmtDate(now)}', size: 1600, color: 'FFFFFF'),
            if (preparedBy.isNotEmpty)
              _para('Imeandaliwa na: $preparedBy',
                  size: 1600, color: 'FFFFFF', before: 400),
          ]),
        ]));
      } else if (kind == 'summary') {
        slides.add(_contentSlide(
          'Muhtasari',
          [
            _table(4, 'Summary', _m, 1100000, [6800000, _cw - 6800000], null,
                summaryRows,
                rightCols: {1}),
          ],
          footer,
          idx,
          total,
        ));
      } else if (kind.startsWith('holders:')) {
        final c = int.parse(kind.substring(8));
        final n = chunks.length;
        final title =
            'Rejista ya wanahisa${n > 1 ? ' (${c + 1}/$n)' : ''}';
        final List<String> body;
        if (holderRows.isEmpty) {
          body = [
            _textBox(4, 'Empty', _m, 1200000, _cw, 600000,
                [_para('Bado hakuna hisa zilizotolewa.', size: 1800)]),
          ];
        } else {
          body = [
            _table(
              4,
              'Holders',
              _m,
              1100000,
              [500000, 4200000, 2400000, 1400000, 1100000, _cw - 9600000],
              ['#', 'Mwanahisa', 'Aina', 'Hisa', 'Asilimia', 'Thamani (TZS)'],
              chunks[c],
              rightCols: {3, 4, 5},
              boldLast: c == n - 1,
            ),
          ];
        }
        slides.add(_contentSlide(title, body, footer, idx, total));
      } else if (kind == 'types') {
        final ty = 1100000 + _rowH * (typeRows.length + 1) + 250000;
        final paras = <String>[
          for (var i = 0; i < concLines.length; i++)
            _para(concLines[i],
                size: 1600, bold: true, color: _green, before: i == 0 ? 0 : 300),
          if (tafsiri.isNotEmpty)
            _para(tafsiri, size: 1500, before: 900),
        ];
        slides.add(_contentSlide(
          'Mgawanyo na uchambuzi wa umiliki',
          [
            _table(4, 'Types', _m, 1100000, [5000000, 3000000, _cw - 8000000],
                ['Aina', 'Hisa', 'Asilimia'], typeRows,
                rightCols: {1, 2}),
            _textBox(5, 'Analysis', _m, ty, _cw, 6300000 - ty, paras),
          ],
          footer,
          idx,
          total,
        ));
      } else if (kind == 'trend') {
        final body = <String>[];
        var y = 1100000;
        if (trendRows.isNotEmpty) {
          body.add(_table(4, 'Trend', _m, y, [3000000, 4000000, _cw - 7000000],
              ['Mwezi', 'Mabadiliko ya hisa', 'Jumla ya hisa'], trendRows,
              rightCols: {1, 2}));
          y += _rowH * (trendRows.length + 1) + 250000;
        } else {
          body.add(_textBox(4, 'NoTrend', _m, y, _cw, 500000,
              [_para('Hakuna miamala bado.', size: 1600)]));
          y += 700000;
        }
        final paras = <String>[
          for (var i = 0; i < forecastLines.length; i++)
            _para(forecastLines[i],
                size: 1500, bold: true, color: _green, before: i == 0 ? 0 : 200),
          _para(trendNote, size: 1200, color: _grey, before: 400),
        ];
        body.add(_textBox(5, 'Forecast', _m, y, _cw, 6350000 - y, paras));
        slides.add(_contentSlide('Mwenendo na utabiri', body, footer, idx, total));
      }
    }

    return _assemble(slides);
  }

  // ------------------------------------------------------------ Kufunga

  static List<int> _bytesOf(ArchiveFile f) => f.content as List<int>;

  static Future<Uint8List> _assemble(List<String> slides) async {
    final data = await rootBundle.load(_templateAsset);
    final src = ZipDecoder().decodeBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));

    final ids = StringBuffer();
    final rels = StringBuffer();
    final overrides = StringBuffer();
    for (var n = 1; n <= slides.length; n++) {
      ids.write('<p:sldId id="${255 + n}" r:id="rId${100 + n}"/>');
      rels.write('<Relationship Id="rId${100 + n}" '
          'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" '
          'Target="slides/slide$n.xml"/>');
      overrides.write('<Override PartName="/ppt/slides/slide$n.xml" '
          'ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>');
    }

    final out = Archive();
    void addText(String name, String text) {
      final bytes = utf8.encode(text);
      out.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    for (final f in src.files) {
      if (!f.isFile) continue;
      if (f.name == 'ppt/presentation.xml') {
        addText(
          f.name,
          utf8.decode(_bytesOf(f)).replaceFirst('</p:sldMasterIdLst>',
              '</p:sldMasterIdLst><p:sldIdLst>$ids</p:sldIdLst>'),
        );
      } else if (f.name == 'ppt/_rels/presentation.xml.rels') {
        addText(
          f.name,
          utf8.decode(_bytesOf(f))
              .replaceFirst('</Relationships>', '$rels</Relationships>'),
        );
      } else if (f.name == '[Content_Types].xml') {
        addText(
          f.name,
          utf8.decode(_bytesOf(f)).replaceFirst('</Types>', '$overrides</Types>'),
        );
      } else {
        final bytes = _bytesOf(f);
        out.addFile(ArchiveFile(f.name, bytes.length, bytes));
      }
    }

    const slideRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" '
        'Target="../slideLayouts/slideLayout7.xml"/></Relationships>';
    for (var n = 1; n <= slides.length; n++) {
      addText('ppt/slides/slide$n.xml', slides[n - 1]);
      addText('ppt/slides/_rels/slide$n.xml.rels', slideRels);
    }

    final encoded = ZipEncoder().encode(out);
    if (encoded == null) {
      throw StateError('Imeshindwa kufunga faili la PPT.');
    }
    return Uint8List.fromList(encoded);
  }
}

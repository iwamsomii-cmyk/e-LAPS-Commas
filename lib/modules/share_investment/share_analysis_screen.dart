import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/app_theme.dart';
import '../../core/format.dart';
import '../../data/share_repository.dart';
import '../../models/shareholder.dart';
import '../../services/share_analysis.dart';
import '../../services/file_saver.dart';
import '../../services/share_report_excel.dart';
import '../../services/share_report_pdf.dart';
import '../../services/share_report_pptx.dart';

/// Uchambuzi, utabiri na kuiga hali. Inasoma tu; haibadilishi data.
class ShareAnalysisScreen extends StatefulWidget {
  const ShareAnalysisScreen({super.key});

  @override
  State<ShareAnalysisScreen> createState() => _ShareAnalysisScreenState();
}

class _ShareAnalysisScreenState extends State<ShareAnalysisScreen> {
  final _repo = ShareRepository.instance;
  bool _loading = true;
  ShareRules _rules = ShareRules.defaults;
  List<Shareholder> _holders = [];
  List<MonthlyChange> _changes = [];
  ShareStats _stats = const ShareStats(0, 0, 0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rules = await _repo.getRules();
    final holders = await _repo.listShareholders(includeInactive: false);
    final changes = await _repo.monthlyChanges();
    final stats = await _repo.stats();
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _holders = holders;
      _changes = changes;
      _stats = stats;
      _loading = false;
    });
  }

  /// Inafungua onyesho la PDF lenye vitufe vya Print na Save/Share.
  Future<void> _openPdf() async {
    try {
      await Printing.layoutPdf(
        name: ShareReportPdf.fileName(),
        onLayout: (_) => ShareReportPdf.build(),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imeshindwa kutengeneza PDF: $e')));
    }
  }

  Future<void> _saveExcel() async {
    try {
      final bytes = await ShareReportExcel.build();
      final path = await FileSaver.save(
        fileName: ShareReportExcel.fileName(),
        bytes: bytes,
        extension: 'xlsx',
        dialogTitle: 'Hifadhi ripoti ya Excel',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(path == null
              ? 'Haikuhifadhiwa.'
              : 'Imehifadhiwa: $path')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imeshindwa kutengeneza Excel: $e')));
    }
  }

  Future<void> _savePptx() async {
    try {
      final bytes = await ShareReportPptx.build();
      final path = await FileSaver.save(
        fileName: ShareReportPptx.fileName(),
        bytes: bytes,
        extension: 'pptx',
        dialogTitle: 'Hifadhi ripoti ya PowerPoint',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(path == null
              ? 'Haikuhifadhiwa.'
              : 'Imehifadhiwa: $path')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imeshindwa kutengeneza PPT: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Uchambuzi wa hisa'),
          actions: [
            IconButton(
              tooltip: 'Ripoti ya PowerPoint (hifadhi)',
              icon: const Icon(Icons.slideshow),
              onPressed: _loading ? null : _savePptx,
            ),
            IconButton(
              tooltip: 'Ripoti ya Excel (hifadhi)',
              icon: const Icon(Icons.table_chart),
              onPressed: _loading ? null : _saveExcel,
            ),
            IconButton(
              tooltip: 'Ripoti ya PDF (chapisha / hifadhi)',
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: _loading ? null : _openPdf,
            ),
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Umiliki'),
              Tab(text: 'Mwenendo'),
              Tab(text: 'Kuiga hali'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(children: [
                _ownershipTab(),
                _trendTab(),
                _ScenarioTab(holders: _holders, rules: _rules),
              ]),
      ),
    );
  }

  Widget _page(List<Widget> children) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(padding: const EdgeInsets.all(16), children: children),
        ),
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(t,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      );

  Widget _bar(String label, double pct, String right, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 150, child: Text(label, overflow: TextOverflow.ellipsis)),
        Expanded(
          child: LinearProgressIndicator(
            value: (pct / 100).clamp(0.0, 1.0),
            minHeight: 12,
            color: color ?? AppTheme.primary,
          ),
        ),
        SizedBox(
            width: 110,
            child: Text(right, textAlign: TextAlign.right)),
      ]),
    );
  }

  // ---------- Tab 1: Umiliki ----------
  Widget _ownershipTab() {
    final issued = ShareAnalysis.issuedOf(_holders);
    if (issued == 0) {
      return _page([
        const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: Text('Bado hakuna hisa zilizotolewa.'))),
      ]);
    }
    final conc = ShareAnalysis.concentration(_holders);
    final slices = ShareAnalysis.byType(_holders);
    final owners = _holders.where((h) => h.shares > 0).toList();

    final concColor = conc.level == 'Juu'
        ? Colors.red
        : (conc.level == 'Wastani' ? Colors.orange : Colors.green);

    return _page([
      _title('Mgawanyo kwa wanahisa'),
      for (final h in owners)
        _bar(h.fullName, h.shares * 100 / issued,
            '${fmtInt(h.shares)} (${fmtPct(double.parse((h.shares * 100 / issued).toStringAsFixed(2)))})'),
      _title('Mgawanyo kwa aina'),
      for (final s in slices)
        _bar(s.type.label, s.pct,
            '${fmtInt(s.shares)} (${fmtPct(double.parse(s.pct.toStringAsFixed(2)))})'),
      _title('Mkusanyiko wa umiliki'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Mwenye hisa nyingi zaidi: '
                '${fmtPct(double.parse(conc.top1Pct.toStringAsFixed(2)))}'),
            Text('Watatu wakubwa kwa pamoja: '
                '${fmtPct(double.parse(conc.top3Pct.toStringAsFixed(2)))}'),
            Row(children: [
              Text('Kiwango cha mkusanyiko (HHI ${fmtInt(conc.hhi.round())}): '),
              Text(conc.level,
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: concColor)),
            ]),
          ]),
        ),
      ),
      _title('Tafsiri'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(_interpretOwnership(conc, issued)),
        ),
      ),
    ]);
  }

  String _interpretOwnership(Concentration c, int issued) =>
      ShareAnalysis.interpretOwnership(c, issued, _stats, _rules);

  // ---------- Tab 2: Mwenendo na utabiri ----------
  Widget _trendTab() {
    final trend = ShareAnalysis.trend(_changes);
    final now = DateTime.now();
    final cur = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final f = ShareAnalysis.forecast(
      changes: _changes,
      currentMonth: cur,
      issued: _stats.issued,
      externalHeld: _stats.externalHeld,
      rules: _rules,
    );
    final maxV = trend.isEmpty
        ? 1
        : trend.map((t) => t.cumulative).reduce((a, b) => a > b ? a : b);

    String months(int? m) {
      if (m == null) return 'Haitafikiwa kwa kasi ya sasa';
      if (m == 0) return 'Tayari imefikiwa';
      return 'Takriban miezi $m';
    }

    return _page([
      _title('Hisa zilizotolewa (jumla kwa mwezi)'),
      if (trend.isEmpty)
        const Text('Hakuna miamala bado.')
      else
        SizedBox(
          height: 190,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final t in trend)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(fmtInt(t.cumulative),
                          style: const TextStyle(fontSize: 11)),
                      const SizedBox(height: 4),
                      Container(
                        width: 36,
                        height: maxV <= 0
                            ? 2
                            : (t.cumulative / maxV * 120).clamp(2.0, 120.0),
                        color: AppTheme.primary,
                      ),
                      const SizedBox(height: 4),
                      Text(t.month, style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      _title('Utabiri'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (f.avgMonthlyTotal != null) ...[
              Text('Wastani wa ongezeko: ${fmtInt(f.avgMonthlyTotal!.round())} hisa kwa mwezi '
                  '(wawekezaji wa nje: ${fmtInt(f.avgMonthlyExternal!.round())})'),
              const SizedBox(height: 8),
              Text('Hisa zote zilizoidhinishwa: ${months(f.monthsToTotal)}'),
              Text('Kikomo cha wawekezaji wa nje: ${months(f.monthsToExternalCap)}'),
              const SizedBox(height: 8),
            ],
            Text(f.note, style: const TextStyle(color: Colors.grey)),
          ]),
        ),
      ),
    ]);
  }
}

// ---------- Tab 3: Kuiga hali ----------
class _ScenarioTab extends StatefulWidget {
  final List<Shareholder> holders;
  final ShareRules rules;
  const _ScenarioTab({required this.holders, required this.rules});

  @override
  State<_ScenarioTab> createState() => _ScenarioTabState();
}

class _ScenarioTabState extends State<_ScenarioTab> {
  final _shares = TextEditingController();
  Shareholder? _target;
  ScenarioResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.holders.isNotEmpty) _target = widget.holders.first;
  }

  @override
  void dispose() {
    _shares.dispose();
    super.dispose();
  }

  void _run() {
    final n = parseInt(_shares.text);
    if (_target == null || n == null || n <= 0) {
      setState(() {
        _error = 'Chagua mwanahisa na andika idadi sahihi ya hisa.';
        _result = null;
      });
      return;
    }
    setState(() {
      _error = null;
      _result = ShareAnalysis.scenario(
        holders: widget.holders,
        holderId: _target!.id,
        add: n,
        rules: widget.rules,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.holders.isEmpty) {
      return const Center(child: Text('Ongeza wanahisa kwanza.'));
    }
    final r = _result;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
                'Jaribu: nini kingetokea kama mwanahisa angepewa hisa mpya? '
                'Hakuna kinachohifadhiwa.'),
            const SizedBox(height: 12),
            DropdownButtonFormField<Shareholder>(
              value: _target,
              decoration: const InputDecoration(labelText: 'Atakayepewa hisa'),
              items: [
                for (final h in widget.holders)
                  DropdownMenuItem(value: h, child: Text(h.fullName)),
              ],
              onChanged: (v) => setState(() => _target = v),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _shares,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Idadi ya hisa mpya'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
                onPressed: _run,
                icon: const Icon(Icons.calculate),
                label: const Text('Kokotoa')),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            if (r != null) ...[
              const SizedBox(height: 16),
              for (final w in r.warnings)
                Card(
                  color: Colors.orange.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('Onyo: $w'),
                  ),
                ),
              Text('Jumla mpya iliyotolewa: ${fmtInt(r.newIssued)}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Table(
                columnWidths: const {
                  0: FlexColumnWidth(2.2),
                  1: FlexColumnWidth(1),
                  2: FlexColumnWidth(1),
                  3: FlexColumnWidth(1),
                },
                children: [
                  const TableRow(children: [
                    Padding(
                        padding: EdgeInsets.all(6),
                        child: Text('Mwanahisa',
                            style: TextStyle(fontWeight: FontWeight.bold))),
                    Padding(
                        padding: EdgeInsets.all(6),
                        child: Text('Kabla',
                            style: TextStyle(fontWeight: FontWeight.bold))),
                    Padding(
                        padding: EdgeInsets.all(6),
                        child: Text('Baada',
                            style: TextStyle(fontWeight: FontWeight.bold))),
                    Padding(
                        padding: EdgeInsets.all(6),
                        child: Text('Hisa',
                            style: TextStyle(fontWeight: FontWeight.bold))),
                  ]),
                  for (final row in r.rows)
                    TableRow(children: [
                      Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(row.holder.fullName)),
                      Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(fmtPct(double.parse(
                              row.beforePct.toStringAsFixed(2))))),
                      Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(
                              fmtPct(double.parse(
                                  row.afterPct.toStringAsFixed(2))),
                              style: TextStyle(
                                  color: row.afterPct < row.beforePct
                                      ? Colors.red
                                      : Colors.green))),
                      Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(fmtInt(row.afterShares))),
                    ]),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                  'Nyekundu = asilimia imepungua (dilution); kijani = imeongezeka.',
                  style: TextStyle(color: Colors.grey)),
            ],
          ],
        ),
      ),
    );
  }
}

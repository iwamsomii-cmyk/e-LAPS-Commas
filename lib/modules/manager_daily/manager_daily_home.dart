import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/app_info.dart';
import '../../core/app_theme.dart';
import '../../core/format.dart';
import '../../data/daily_repository.dart';
import '../../models/daily_entry.dart';
import '../../services/daily_report_excel.dart';
import '../../services/daily_report_pdf.dart';
import '../../services/file_saver.dart';
import 'daily_entry_form_screen.dart';

enum _Period { today, week, month, year, custom }

extension on _Period {
  String get label {
    switch (this) {
      case _Period.today:
        return 'Leo';
      case _Period.week:
        return 'Wiki hii';
      case _Period.month:
        return 'Mwezi huu';
      case _Period.year:
        return 'Mwaka huu';
      case _Period.custom:
        return 'Chagua tarehe';
    }
  }
}

/// Manager Daily: matumizi, mapato na akiba za kila siku (Admin tu).
class ManagerDailyHome extends StatefulWidget {
  const ManagerDailyHome({super.key});

  @override
  State<ManagerDailyHome> createState() => _ManagerDailyHomeState();
}

class _ManagerDailyHomeState extends State<ManagerDailyHome> {
  final _repo = DailyRepository.instance;
  _Period _period = _Period.month;
  DateTimeRange? _custom;
  DailyTotals _totals = const DailyTotals(0, 0, 0);
  List<CategoryTotal> _byCat = [];
  List<DailyEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTimeRange get _range {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (_period) {
      case _Period.today:
        return DateTimeRange(start: today, end: today);
      case _Period.week:
        final start = today.subtract(Duration(days: today.weekday - 1));
        return DateTimeRange(start: start, end: today);
      case _Period.month:
        return DateTimeRange(
            start: DateTime(today.year, today.month, 1), end: today);
      case _Period.year:
        return DateTimeRange(start: DateTime(today.year, 1, 1), end: today);
      case _Period.custom:
        return _custom ?? DateTimeRange(start: today, end: today);
    }
  }

  Future<void> _load() async {
    final r = _range;
    final totals = await _repo.totals(r.start, r.end);
    final byCat = await _repo.expenseByCategory(r.start, r.end);
    final entries = await _repo.list(r.start, r.end);
    if (!mounted) return;
    setState(() {
      _totals = totals;
      _byCat = byCat;
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _choosePeriod(_Period p) async {
    if (p == _Period.custom) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        initialDateRange: _range,
      );
      if (picked == null) return;
      _custom = picked;
    }
    setState(() => _period = p);
    _load();
  }

  Future<void> _openForm({DailyEntry? existing, EntryType? type}) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DailyEntryFormScreen(
          existing: existing,
          initialType: type ?? existing?.type ?? EntryType.expense,
        ),
      ),
    );
    if (changed == true) _load();
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  /// Ripoti ya PDF ya kipindi kilichochaguliwa (Print / Save / Share).
  Future<void> _openPdf() async {
    final r = _range;
    try {
      await Printing.layoutPdf(
        name: DailyReportPdf.fileName(r.start, r.end),
        onLayout: (_) => DailyReportPdf.build(r.start, r.end),
      );
    } catch (e) {
      if (mounted) _msg('Imeshindwa kutengeneza PDF: $e');
    }
  }

  Future<void> _saveExcel() async {
    final r = _range;
    try {
      final bytes = await DailyReportExcel.build(r.start, r.end);
      final path = await FileSaver.save(
        fileName: DailyReportExcel.fileName(r.start, r.end),
        bytes: bytes,
        extension: 'xlsx',
        dialogTitle: 'Hifadhi ripoti ya Excel',
      );
      if (mounted) _msg(path == null ? 'Haikuhifadhiwa.' : 'Imehifadhiwa: $path');
    } catch (e) {
      if (mounted) _msg('Imeshindwa kutengeneza Excel: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _range;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppInfo.moduleDaily),
        actions: [
          IconButton(
            tooltip: 'Ripoti ya Excel (hifadhi)',
            icon: const Icon(Icons.table_chart),
            onPressed: _loading ? null : _saveExcel,
          ),
          IconButton(
            tooltip: 'Ripoti ya PDF (chapisha)',
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _loading ? null : _openPdf,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Rekodi'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final p in _Period.values)
                          ChoiceChip(
                            label: Text(p.label),
                            selected: _period == p,
                            onSelected: (_) => _choosePeriod(p),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      r.start == r.end
                          ? fmtDate(r.start)
                          : '${fmtDate(r.start)} - ${fmtDate(r.end)}',
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    _summary(),
                    const SizedBox(height: 16),
                    _quickAdd(),
                    if (_byCat.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _categoryCard(),
                    ],
                    const SizedBox(height: 20),
                    const Text('Rekodi',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    if (_entries.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(
                            child: Text('Hakuna rekodi kwenye kipindi hiki. '
                                'Bonyeza "Rekodi" kuongeza.')),
                      ),
                    ..._entryList(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _summary() {
    final bal = _totals.balance;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _stat('Mapato', fmtTzs(_totals.revenue), EntryType.revenue.color),
        _stat('Matumizi', fmtTzs(_totals.expense), EntryType.expense.color),
        _stat('Akiba', fmtTzs(_totals.saving), EntryType.saving.color),
        _stat('Baki (mapato - matumizi)', fmtTzs(bal),
            bal < 0 ? Colors.red : AppTheme.primary),
      ],
    );
  }

  Widget _stat(String label, String value, Color color) {
    return SizedBox(
      width: 190,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 6),
              Text(value,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: color)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickAdd() {
    return Row(
      children: [
        for (final t in EntryType.values) ...[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _openForm(type: t),
              icon: Icon(t.icon, color: t.color),
              label: Text(t.label),
            ),
          ),
          if (t != EntryType.values.last) const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _categoryCard() {
    final total = _totals.expense;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Matumizi kwa kundi',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            for (final c in _byCat) ...[
              Row(
                children: [
                  Expanded(child: Text(c.category)),
                  Text(fmtTzs(c.total),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: total == 0 ? 0 : (c.total / total).clamp(0.0, 1.0),
                minHeight: 6,
                color: EntryType.expense.color,
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }

  /// Rekodi zikiwa zimepangwa kwa siku, kila siku na jumla yake.
  List<Widget> _entryList() {
    final widgets = <Widget>[];
    DateTime? current;
    for (var i = 0; i < _entries.length; i++) {
      final e = _entries[i];
      if (current == null || current != e.date) {
        current = e.date;
        final day = _entries.where((x) => x.date == e.date);
        final dayExp = day
            .where((x) => x.type == EntryType.expense)
            .fold<double>(0, (s, x) => s + x.amount);
        final dayRev = day
            .where((x) => x.type == EntryType.revenue)
            .fold<double>(0, (s, x) => s + x.amount);
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(fmtDate(e.date),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: AppTheme.primary)),
              ),
              Text(
                'Mapato ${fmtInt(dayRev)}  |  Matumizi ${fmtInt(dayExp)}',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ));
      }
      widgets.add(_entryTile(e));
    }
    return widgets;
  }

  Widget _entryTile(DailyEntry e) {
    final sign = e.type == EntryType.expense ? '-' : '+';
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: e.type.color,
          child: Icon(e.type.icon, color: Colors.white),
        ),
        title: Text(e.category),
        subtitle: Text(
            e.description.isEmpty ? e.type.label : '${e.type.label} • ${e.description}'),
        trailing: Text(
          '$sign${fmtTzs(e.amount)}',
          style: TextStyle(fontWeight: FontWeight.bold, color: e.type.color),
        ),
        onTap: () => _openForm(existing: e),
      ),
    );
  }
}

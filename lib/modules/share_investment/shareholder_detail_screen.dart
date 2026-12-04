import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/format.dart';
import '../../data/share_repository.dart';
import '../../models/app_user.dart';
import '../../models/shareholder.dart';
import '../../services/session.dart';
import 'shareholder_form_screen.dart';

enum _Action { issue, transfer, buyback }

class ShareholderDetailScreen extends StatefulWidget {
  final int shareholderId;
  const ShareholderDetailScreen({super.key, required this.shareholderId});

  @override
  State<ShareholderDetailScreen> createState() =>
      _ShareholderDetailScreenState();
}

class _ShareholderDetailScreenState extends State<ShareholderDetailScreen> {
  final _repo = ShareRepository.instance;
  Shareholder? _holder;
  List<ShareTx> _txs = [];
  ShareRules _rules = ShareRules.defaults;
  int _issuedTotal = 0;

  bool get _canEdit => Session.instance.user!.role.canEditShares;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final h = await _repo.getShareholder(widget.shareholderId);
    final txs = await _repo.listTransactions(widget.shareholderId);
    final rules = await _repo.getRules();
    final st = await _repo.stats();
    if (!mounted) return;
    setState(() {
      _holder = h;
      _txs = txs;
      _rules = rules;
      _issuedTotal = st.issued;
    });
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _edit() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => ShareholderFormScreen(existing: _holder)),
    );
    _load();
  }

  Future<void> _runAction(_Action action) async {
    final h = _holder!;
    final others = (await _repo.listShareholders(includeInactive: false))
        .where((o) => o.id != h.id)
        .toList();
    if (!mounted) return;

    if (action == _Action.transfer && others.isEmpty) {
      _msg('Hakuna mwanahisa mwingine wa kupokea hisa.');
      return;
    }

    final shares = TextEditingController();
    final price = TextEditingController(text: _rules.pricePerShare.toString());
    final note = TextEditingController();
    DateTime date = DateTime.now();
    Shareholder? target = others.isEmpty ? null : others.first;
    String? error;

    final title = switch (action) {
      _Action.issue => 'Ongeza hisa mpya',
      _Action.transfer => 'Hamisha hisa kwenda kwa mwingine',
      _Action.buyback => 'Kampuni inunue hisa',
    };

    final done = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (action == _Action.transfer)
                  DropdownButtonFormField<Shareholder>(
                    value: target,
                    decoration: const InputDecoration(labelText: 'Anayepokea'),
                    items: [
                      for (final o in others)
                        DropdownMenuItem(value: o, child: Text(o.fullName)),
                    ],
                    onChanged: (v) => setD(() => target = v),
                  ),
                TextField(
                  controller: shares,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Idadi ya hisa'),
                ),
                TextField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Bei kwa hisa (TZS)'),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text('Tarehe: ${fmtDate(date)}')),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: date,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (d != null) setD(() => date = d);
                    },
                    child: const Text('Badilisha'),
                  ),
                ]),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(labelText: 'Maelezo'),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child:
                        Text(error!, style: const TextStyle(color: Colors.red)),
                  ),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Ghairi')),
            FilledButton(
              onPressed: () async {
                final n = parseInt(shares.text);
                final p = parseDouble(price.text);
                if (n == null || n <= 0 || p == null || p <= 0) {
                  setD(() => error = 'Andika idadi na bei sahihi.');
                  return;
                }
                final ShareResult res;
                switch (action) {
                  case _Action.issue:
                    res = await _repo.issueShares(
                        shareholderId: h.id,
                        shares: n,
                        price: p,
                        date: date,
                        note: note.text);
                  case _Action.transfer:
                    res = await _repo.transfer(
                        fromId: h.id,
                        toId: target!.id,
                        shares: n,
                        price: p,
                        date: date,
                        note: note.text);
                  case _Action.buyback:
                    res = await _repo.buyback(
                        shareholderId: h.id,
                        shares: n,
                        price: p,
                        date: date,
                        note: note.text);
                }
                if (!res.ok) {
                  setD(() => error = res.error);
                  return;
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Hifadhi'),
            ),
          ],
        ),
      ),
    );

    if (done == true) {
      _msg('Muamala umehifadhiwa.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = _holder;
    if (h == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mwanahisa')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final pct = _issuedTotal == 0 ? 0.0 : h.shares * 100 / _issuedTotal;

    return Scaffold(
      appBar: AppBar(
        title: Text(h.fullName),
        actions: [
          if (_canEdit)
            IconButton(
                tooltip: 'Hariri',
                icon: const Icon(Icons.edit),
                onPressed: _edit),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(h.type.label +
                          (h.active ? '' : ' • Amezimwa')),
                      const SizedBox(height: 10),
                      Text('${fmtInt(h.shares)} hisa',
                          style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primary)),
                      Text(
                          'Asilimia ${fmtPct(double.parse(pct.toStringAsFixed(2)))} • '
                          'Thamani ${fmtTzs(h.shares * _rules.pricePerShare)}'),
                      if (h.phone.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text('Simu: ${h.phone}'),
                      ],
                      if (h.email.isNotEmpty) Text('Barua pepe: ${h.email}'),
                      if (h.notes.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(h.notes),
                      ],
                    ],
                  ),
                ),
              ),
              if (_canEdit && h.active) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  FilledButton.icon(
                    onPressed: () => _runAction(_Action.issue),
                    icon: const Icon(Icons.add),
                    label: const Text('Ongeza hisa'),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        h.shares > 0 ? () => _runAction(_Action.transfer) : null,
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Hamisha'),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        h.shares > 0 ? () => _runAction(_Action.buyback) : null,
                    icon: const Icon(Icons.remove_circle_outline),
                    label: const Text('Kampuni inunue'),
                  ),
                ]),
              ],
              const SizedBox(height: 20),
              const Text('Historia ya miamala',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              if (_txs.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Hakuna miamala bado.')),
                ),
              for (final t in _txs)
                Card(
                  child: ListTile(
                    leading: Icon(
                      t.shares >= 0 ? Icons.arrow_downward : Icons.arrow_upward,
                      color: t.shares >= 0 ? Colors.green : Colors.red,
                    ),
                    title: Text(t.type.label +
                        (t.counterpartyName != null
                            ? ' — ${t.counterpartyName}'
                            : '')),
                    subtitle: Text(
                        '${fmtDate(t.date)} • ${fmtTzs(t.pricePerShare)} kwa hisa'
                        '${t.note.isEmpty ? '' : '\n${t.note}'}'),
                    isThreeLine: t.note.isNotEmpty,
                    trailing: Text(
                      '${t.shares >= 0 ? '+' : ''}${fmtInt(t.shares)}',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: t.shares >= 0 ? Colors.green : Colors.red),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

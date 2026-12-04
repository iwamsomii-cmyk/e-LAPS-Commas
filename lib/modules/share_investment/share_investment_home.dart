import 'package:flutter/material.dart';

import '../../core/app_info.dart';
import '../../core/app_theme.dart';
import '../../core/format.dart';
import '../../data/share_repository.dart';
import '../../models/app_user.dart';
import '../../models/shareholder.dart';
import '../../services/session.dart';
import 'share_analysis_screen.dart';
import 'share_rules_dialog.dart';
import 'shareholder_detail_screen.dart';
import 'shareholder_form_screen.dart';

/// Dashibodi ya Share & Investment: muhtasari wa hisa na rejista ya wanahisa.
class ShareInvestmentHome extends StatefulWidget {
  const ShareInvestmentHome({super.key});

  @override
  State<ShareInvestmentHome> createState() => _ShareInvestmentHomeState();
}

class _ShareInvestmentHomeState extends State<ShareInvestmentHome> {
  final _repo = ShareRepository.instance;
  ShareRules _rules = ShareRules.defaults;
  ShareStats _stats = const ShareStats(0, 0, 0);
  List<Shareholder> _holders = [];
  bool _loading = true;
  bool _showInactive = false;

  bool get _canEdit => Session.instance.user!.role.canEditShares;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rules = await _repo.getRules();
    final stats = await _repo.stats();
    final holders = await _repo.listShareholders();
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _stats = stats;
      _holders = holders;
      _loading = false;
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  Future<void> _editRules() async {
    final changed = await showShareRulesDialog(context, _rules);
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final visible =
        _holders.where((h) => _showInactive || h.active).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppInfo.moduleShares),
        actions: [
          IconButton(
            tooltip: 'Uchambuzi na utabiri',
            icon: const Icon(Icons.insights),
            onPressed: () => _open(const ShareAnalysisScreen()),
          ),
          if (_canEdit)
            IconButton(
              tooltip: 'Mipangilio ya hisa',
              icon: const Icon(Icons.tune),
              onPressed: _editRules,
            ),
        ],
      ),
      floatingActionButton: _canEdit
          ? FloatingActionButton.extended(
              onPressed: () => _open(const ShareholderFormScreen()),
              icon: const Icon(Icons.person_add),
              label: const Text('Mwanahisa'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  children: [
                    _summary(),
                    const SizedBox(height: 16),
                    _externalCard(),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Rejista ya wanahisa',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                        const Text('Walio zimwa'),
                        Switch(
                          value: _showInactive,
                          onChanged: (v) => setState(() => _showInactive = v),
                        ),
                      ],
                    ),
                    if (visible.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(
                            child: Text('Bado hakuna wanahisa. '
                                'Bonyeza "Mwanahisa" kuongeza.')),
                      ),
                    for (final h in visible) _holderTile(h),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _summary() {
    final left = _rules.totalShares - _stats.issued;
    final value = _stats.issued * _rules.pricePerShare;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _stat('Hisa zilizoidhinishwa', fmtInt(_rules.totalShares)),
        _stat('Zilizotolewa', fmtInt(_stats.issued)),
        _stat('Zilizobaki', fmtInt(left)),
        _stat('Bei kwa hisa', fmtTzs(_rules.pricePerShare)),
        _stat('Thamani ya hisa zilizotolewa', fmtTzs(value)),
        _stat('Wanahisa wenye hisa', fmtInt(_stats.holders)),
      ],
    );
  }

  Widget _stat(String label, String value) {
    return SizedBox(
      width: 240,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 6),
              Text(value,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _externalCard() {
    final cap = _rules.externalCap;
    final used = _stats.externalHeld;
    final ratio = cap == 0 ? 0.0 : (used / cap).clamp(0.0, 1.0);
    final near = cap > 0 && used >= cap * 0.9;
    final color = used >= cap ? Colors.red : (near ? Colors.orange : AppTheme.primary);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Wawekezaji wa nje (kikomo cha hisa)',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            LinearProgressIndicator(
                value: ratio, minHeight: 10, color: color),
            const SizedBox(height: 8),
            Text('${fmtInt(used)} / ${fmtInt(cap)} hisa'),
            if (used >= cap)
              const Text('Kikomo kimefikiwa. Miamala mipya ya nje imezuiwa '
                  'hadi uamuzi mpya urekodiwe kwenye Mipangilio.',
                  style: TextStyle(color: Colors.red))
            else if (near)
              const Text('Onyo: kikomo kinakaribia.',
                  style: TextStyle(color: Colors.orange)),
          ],
        ),
      ),
    );
  }

  Widget _holderTile(Shareholder h) {
    final pct = _stats.issued == 0 ? 0.0 : h.shares * 100 / _stats.issued;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              h.active ? AppTheme.primary : Colors.grey,
          child: Text(h.fullName.isEmpty ? '?' : h.fullName[0].toUpperCase(),
              style: const TextStyle(color: Colors.white)),
        ),
        title: Text(h.fullName),
        subtitle: Text(
            '${h.type.label}${h.active ? '' : ' • Amezimwa'}'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(fmtInt(h.shares),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(fmtPct(double.parse(pct.toStringAsFixed(2))),
                style: const TextStyle(color: Colors.grey)),
          ],
        ),
        onTap: () => _open(ShareholderDetailScreen(shareholderId: h.id)),
      ),
    );
  }
}

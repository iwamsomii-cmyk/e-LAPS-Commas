import 'package:flutter/material.dart';

import '../core/app_info.dart';
import '../core/app_theme.dart';
import '../core/format.dart';
import '../data/daily_repository.dart';
import '../data/share_repository.dart';
import '../models/app_user.dart';
import '../models/daily_entry.dart';
import '../models/shareholder.dart';
import '../modules/manager_daily/manager_daily_home.dart';
import '../modules/share_investment/share_investment_home.dart';
import '../services/session.dart';
import '../services/update_service.dart';
import 'update_dialog.dart';
import 'user_management_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ShareRules _rules = ShareRules.defaults;
  ShareStats _stats = const ShareStats(0, 0, 0);
  DailyTotals _month = const DailyTotals(0, 0, 0);
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
    _checkUpdate();
  }

  void _snack(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  /// Kimya kimya wakati app inafunguka; kwa kubonyeza menyu inaonyesha majibu yote.
  Future<void> _checkUpdate({bool manual = false}) async {
    if (!UpdateService.configured) {
      if (manual) {
        _snack('Weka jina lako la GitHub kwenye AppInfo.updateRepo kwanza.');
      }
      return;
    }
    try {
      final info = await UpdateService.check();
      if (!mounted) return;
      if (info != null) {
        await showUpdateDialog(context, info);
      } else if (manual) {
        _snack('Una toleo la hivi karibuni (${AppInfo.version}).');
      }
    } catch (_) {
      if (manual && mounted) {
        _snack('Imeshindwa kukagua. Hakikisha una intaneti.');
      }
    }
  }

  Future<void> _load() async {
    final rules = await ShareRepository.instance.getRules();
    final stats = await ShareRepository.instance.stats();
    var month = const DailyTotals(0, 0, 0);
    if (Session.instance.user!.role.canUseDaily) {
      final now = DateTime.now();
      month = await DailyRepository.instance
          .totals(DateTime(now.year, now.month, 1), now);
    }
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _stats = stats;
      _month = month;
      _loaded = true;
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.instance.user!;
    final role = user.role;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppInfo.name),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.account_circle),
            onSelected: (v) {
              if (v == 'users') {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const UserManagementScreen()));
              } else if (v == 'update') {
                _checkUpdate(manual: true);
              } else if (v == 'logout') {
                Session.instance.logout();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text('${user.fullName} (${role.label})'),
              ),
              if (role.canManageUsers)
                const PopupMenuItem(value: 'users', child: Text('Watumiaji')),
              const PopupMenuItem(
                  value: 'update', child: Text('Kagua masasisho')),
              const PopupMenuItem(value: 'logout', child: Text('Toka')),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 10),
              Text(
                'Karibu, ${user.fullName}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary),
              ),
              const SizedBox(height: 6),
              const Text('Chagua huduma unayotaka kutumia',
                  textAlign: TextAlign.center),
              const SizedBox(height: 24),
              _ModuleCard(
                icon: Icons.pie_chart_rounded,
                title: AppInfo.moduleShares,
                subtitle: 'Hisa, wanahisa, uchambuzi na ripoti',
                lines: _loaded
                    ? [
                        'Hisa zilizotolewa: ${fmtInt(_stats.issued)} / ${fmtInt(_rules.totalShares)}',
                        'Wanahisa: ${fmtInt(_stats.holders)}  •  Thamani: ${fmtTzs(_stats.issued * _rules.pricePerShare)}',
                      ]
                    : const [],
                onTap: () => _open(const ShareInvestmentHome()),
              ),
              if (role.canUseDaily) ...[
                const SizedBox(height: 16),
                _ModuleCard(
                  icon: Icons.account_balance_wallet_rounded,
                  title: AppInfo.moduleDaily,
                  subtitle: 'Matumizi, mapato na akiba za kila siku',
                  lines: _loaded
                      ? [
                          'Mwezi huu - Mapato: ${fmtTzs(_month.revenue)}',
                          'Matumizi: ${fmtTzs(_month.expense)}  •  Baki: ${fmtTzs(_month.balance)}',
                          'Akiba: ${fmtTzs(_month.saving)}',
                        ]
                      : const [],
                  onTap: () => _open(const ManagerDailyHome()),
                ),
              ],
              const SizedBox(height: 30),
              const Text('Toleo ${AppInfo.version}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<String> lines;
  final VoidCallback onTap;

  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.lines = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppTheme.primary,
                child: Icon(icon, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(subtitle),
                    if (lines.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      for (final l in lines)
                        Text(l,
                            style: const TextStyle(
                                fontSize: 12.5, color: AppTheme.primary)),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

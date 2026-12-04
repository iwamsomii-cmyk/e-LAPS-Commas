import 'package:flutter/material.dart';

import '../core/app_info.dart';
import '../core/app_theme.dart';
import '../modules/manager_daily/manager_daily_home.dart';
import '../modules/share_investment/share_investment_home.dart';
import '../services/session.dart';
import 'user_management_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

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
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ShareInvestmentHome())),
              ),
              if (role.canUseDaily) ...[
                const SizedBox(height: 16),
                _ModuleCard(
                  icon: Icons.account_balance_wallet_rounded,
                  title: AppInfo.moduleDaily,
                  subtitle: 'Matumizi, mapato na akiba za kila siku',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ManagerDailyHome())),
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
  final VoidCallback onTap;

  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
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

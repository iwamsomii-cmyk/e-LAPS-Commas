import 'package:flutter/material.dart';

import '../../core/app_info.dart';

class ManagerDailyHome extends StatelessWidget {
  const ManagerDailyHome({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppInfo.moduleDaily)),
      body: const Center(child: Text('Itajengwa kwenye Hatua ya 6')),
    );
  }
}

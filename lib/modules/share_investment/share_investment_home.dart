import 'package:flutter/material.dart';

import '../../core/app_info.dart';

class ShareInvestmentHome extends StatelessWidget {
  const ShareInvestmentHome({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppInfo.moduleShares)),
      body: const Center(child: Text('Itajengwa kwenye Hatua ya 3')),
    );
  }
}

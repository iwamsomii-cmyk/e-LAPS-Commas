import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_info.dart';
import '../services/update_service.dart';

/// Inamwonyesha mtumiaji kuwa toleo jipya linapatikana na kumruhusu kulipakua.
Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Toleo jipya linapatikana'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Toleo lako: ${AppInfo.version}\nToleo jipya: ${info.version}'),
            const SizedBox(height: 12),
            const Text(
              'Bonyeza "Pakua", kisha fungua faili lililopakuliwa ili kusasisha. '
              'Data zako zote zitabaki.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Baadaye')),
        FilledButton.icon(
          icon: const Icon(Icons.download),
          label: const Text('Pakua'),
          onPressed: () async {
            final ok = await launchUrl(Uri.parse(info.downloadUrl),
                mode: LaunchMode.externalApplication);
            if (!ok && ctx.mounted) {
              ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                  content: Text('Imeshindwa kufungua kiungo cha kupakua.')));
            }
            if (ctx.mounted) Navigator.pop(ctx);
          },
        ),
      ],
    ),
  );
}

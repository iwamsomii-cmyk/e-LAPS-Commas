import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/share_repository.dart';
import '../../models/shareholder.dart';

/// Mipangilio ya hisa (Admin tu). Kila mabadiliko yanahitaji sababu,
/// inayorekodiwa kwenye historia ya mabadiliko.
/// Inarudisha true kama mabadiliko yamehifadhiwa.
Future<bool?> showShareRulesDialog(BuildContext context, ShareRules rules) {
  final name = TextEditingController(text: rules.companyName);
  final price = TextEditingController(text: rules.pricePerShare.toString());
  final total = TextEditingController(text: fmtInt(rules.totalShares));
  final cap = TextEditingController(text: fmtInt(rules.externalCap));
  final minInv = TextEditingController(text: fmtInt(rules.minInvestment));
  final reason = TextEditingController();
  String? error;

  return showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('Mipangilio ya hisa'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Jina la kampuni')),
              TextField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Bei kwa hisa (TZS)')),
              TextField(
                  controller: total,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Jumla ya hisa zilizoidhinishwa')),
              TextField(
                  controller: cap,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Kikomo cha hisa za wawekezaji wa nje')),
              TextField(
                  controller: minInv,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Kiwango cha chini cha uwekezaji wa nje (TZS)')),
              const SizedBox(height: 12),
              TextField(
                  controller: reason,
                  decoration: const InputDecoration(
                      labelText: 'Sababu / uamuzi (lazima)')),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(error!, style: const TextStyle(color: Colors.red)),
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
              final p = parseDouble(price.text);
              final t = parseInt(total.text);
              final c = parseInt(cap.text);
              final m = parseDouble(minInv.text);
              if (name.text.trim().isEmpty ||
                  p == null || p <= 0 ||
                  t == null || t <= 0 ||
                  c == null || c < 0 ||
                  m == null || m < 0) {
                setD(() => error = 'Hakikisha namba zote ni sahihi.');
                return;
              }
              if (reason.text.trim().isEmpty) {
                setD(() => error = 'Andika sababu ya mabadiliko.');
                return;
              }
              if (c > t) {
                setD(() => error =
                    'Kikomo cha nje hakiwezi kuzidi jumla ya hisa.');
                return;
              }
              final st = await ShareRepository.instance.stats();
              if (t < st.issued) {
                setD(() => error =
                    'Jumla haiwezi kuwa chini ya hisa zilizotolewa (${fmtInt(st.issued)}).');
                return;
              }
              if (c < st.externalHeld) {
                setD(() => error =
                    'Kikomo cha nje hakiwezi kuwa chini ya hisa za nje zilizopo (${fmtInt(st.externalHeld)}).');
                return;
              }
              await ShareRepository.instance.saveRules(
                ShareRules(
                  companyName: name.text.trim(),
                  pricePerShare: p,
                  totalShares: t,
                  externalCap: c,
                  minInvestment: m,
                ),
                reason.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Hifadhi'),
          ),
        ],
      ),
    ),
  );
}

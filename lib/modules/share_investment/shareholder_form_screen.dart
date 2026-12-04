import 'package:flutter/material.dart';

import '../../data/share_repository.dart';
import '../../models/shareholder.dart';

/// Kuongeza mwanahisa mpya, au kuhariri aliyepo (Admin tu).
class ShareholderFormScreen extends StatefulWidget {
  final Shareholder? existing;
  const ShareholderFormScreen({super.key, this.existing});

  @override
  State<ShareholderFormScreen> createState() => _ShareholderFormScreenState();
}

class _ShareholderFormScreenState extends State<ShareholderFormScreen> {
  final _repo = ShareRepository.instance;
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _notes;
  late HolderType _type;
  late bool _active;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.fullName ?? '');
    _phone = TextEditingController(text: e?.phone ?? '');
    _email = TextEditingController(text: e?.email ?? '');
    _notes = TextEditingController(text: e?.notes ?? '');
    _type = e?.type ?? HolderType.internal;
    _active = e?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    ShareResult res = const ShareResult.ok();
    if (_isEdit) {
      res = await _repo.updateShareholder(
        widget.existing!.id,
        fullName: _name.text,
        type: _type,
        phone: _phone.text,
        email: _email.text,
        notes: _notes.text,
        active: _active,
      );
    } else {
      await _repo.addShareholder(
        fullName: _name.text,
        type: _type,
        phone: _phone.text,
        email: _email.text,
        notes: _notes.text,
      );
    }

    if (!mounted) return;
    setState(() => _saving = false);
    if (!res.ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.error!)));
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(_isEdit ? 'Hariri mwanahisa' : 'Mwanahisa mpya')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Jina kamili'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Andika jina' : null,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<HolderType>(
                  value: _type,
                  decoration: const InputDecoration(labelText: 'Aina'),
                  items: [
                    for (final t in HolderType.values)
                      DropdownMenuItem(value: t, child: Text(t.label)),
                  ],
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Simu'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Barua pepe'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _notes,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Maelezo'),
                ),
                if (_isEdit)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Akaunti iko active'),
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
                  ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save),
                  label: Text(_saving ? 'Inahifadhi...' : 'Hifadhi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../core/app_info.dart';
import '../core/app_theme.dart';
import '../data/user_repository.dart';
import '../models/app_user.dart';
import '../services/session.dart';

/// Inaonekana mara ya kwanza tu: kutengeneza akaunti ya Admin.
class SetupAdminScreen extends StatefulWidget {
  final Future<void> Function() onDone;
  const SetupAdminScreen({super.key, required this.onDone});

  @override
  State<SetupAdminScreen> createState() => _SetupAdminScreenState();
}

class _SetupAdminScreenState extends State<SetupAdminScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final u = await UserRepository.instance.createUser(
      username: _user.text,
      fullName: _name.text,
      password: _pass.text,
      role: UserRole.admin,
    );
    if (!mounted) return;
    if (u == null) {
      setState(() {
        _busy = false;
        _error = 'Imeshindikana kutengeneza akaunti.';
      });
      return;
    }
    Session.instance.login(u);
    await widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppInfo.name)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                children: [
                  const Icon(Icons.admin_panel_settings,
                      size: 64, color: AppTheme.primary),
                  const SizedBox(height: 8),
                  const Text('Tengeneza akaunti ya Admin',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text(
                      'Hii ni mara ya kwanza. Admin ana ruhusa zote.',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(
                        labelText: 'Jina kamili', border: OutlineInputBorder()),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Andika jina' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _user,
                    decoration: const InputDecoration(
                        labelText: 'Jina la kuingia (username)',
                        border: OutlineInputBorder()),
                    validator: (v) => (v == null || v.trim().length < 3)
                        ? 'Angalau herufi 3'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _pass,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Nywila', border: OutlineInputBorder()),
                    validator: (v) => (v == null || v.length < 6)
                        ? 'Angalau herufi 6'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _pass2,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Rudia nywila', border: OutlineInputBorder()),
                    validator: (v) =>
                        v != _pass.text ? 'Nywila hazifanani' : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: _busy ? null : _save,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Hifadhi na Endelea'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

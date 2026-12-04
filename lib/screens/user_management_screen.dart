import 'package:flutter/material.dart';

import '../data/user_repository.dart';
import '../models/app_user.dart';
import '../services/session.dart';

/// Admin tu: kuongeza watumiaji, kubadilisha jukumu, kuzima akaunti, kureset nywila.
class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final _repo = UserRepository.instance;
  List<AppUser> _users = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await _repo.listUsers();
    if (mounted) {
      setState(() {
        _users = list;
        _loading = false;
      });
    }
  }

  void _msg(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _addUser() async {
    final name = TextEditingController();
    final user = TextEditingController();
    final pass = TextEditingController();
    UserRole role = UserRole.viewer;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Ongeza mtumiaji'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Jina kamili')),
              TextField(
                  controller: user,
                  decoration: const InputDecoration(labelText: 'Username')),
              TextField(
                  controller: pass,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Nywila (angalau 6)')),
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                value: role,
                decoration: const InputDecoration(labelText: 'Jukumu'),
                items: UserRole.values
                    .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
                    .toList(),
                onChanged: (v) => setD(() => role = v ?? role),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Ghairi')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Hifadhi')),
          ],
        ),
      ),
    );

    if (ok != true) return;
    if (name.text.trim().isEmpty ||
        user.text.trim().length < 3 ||
        pass.text.length < 6) {
      _msg('Jaza vizuri: jina, username (3+), nywila (6+)');
      return;
    }
    final created = await _repo.createUser(
        username: user.text, fullName: name.text, password: pass.text, role: role);
    _msg(created == null ? 'Username hiyo tayari ipo' : 'Mtumiaji ameongezwa');
    _load();
  }

  Future<void> _editUser(AppUser u) async {
    final me = Session.instance.user!;
    final isMe = u.id == me.id;
    final name = TextEditingController(text: u.fullName);
    final newPass = TextEditingController();
    UserRole role = u.role;
    bool active = u.active;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Hariri: ${u.username}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Jina kamili')),
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                value: role,
                decoration: const InputDecoration(labelText: 'Jukumu'),
                items: UserRole.values
                    .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
                    .toList(),
                onChanged: isMe ? null : (v) => setD(() => role = v ?? role),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Akaunti iko active'),
                value: active,
                onChanged: isMe ? null : (v) => setD(() => active = v),
              ),
              TextField(
                  controller: newPass,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Nywila mpya (acha tupu kama hubadilishi)')),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Ghairi')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Hifadhi')),
          ],
        ),
      ),
    );

    if (ok != true) return;
    if (name.text.trim().isEmpty) {
      _msg('Jina haliwezi kuwa tupu');
      return;
    }
    if (newPass.text.isNotEmpty && newPass.text.length < 6) {
      _msg('Nywila mpya iwe na angalau herufi 6');
      return;
    }
    // Lazima abaki Admin mmoja active angalau.
    final losesAdmin = u.role == UserRole.admin &&
        u.active &&
        (role != UserRole.admin || !active);
    if (losesAdmin && await _repo.countActiveAdmins() <= 1) {
      _msg('Lazima abaki Admin mmoja aliye active');
      return;
    }

    await _repo.updateUser(u.id, fullName: name.text, role: role, active: active);
    if (newPass.text.isNotEmpty) await _repo.resetPassword(u.id, newPass.text);
    _msg('Imehifadhiwa');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Watumiaji')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addUser,
        icon: const Icon(Icons.person_add),
        label: const Text('Ongeza'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 90),
              itemCount: _users.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final u = _users[i];
                return ListTile(
                  leading: CircleAvatar(
                      child: Text(u.fullName.isEmpty
                          ? '?'
                          : u.fullName[0].toUpperCase())),
                  title: Text(u.fullName),
                  subtitle: Text(
                      '@${u.username} • ${u.role.label}${u.active ? '' : ' • IMEZIMWA'}'),
                  trailing: const Icon(Icons.edit),
                  onTap: () => _editUser(u),
                );
              },
            ),
    );
  }
}

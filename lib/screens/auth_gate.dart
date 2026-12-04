import 'package:flutter/material.dart';

import '../data/user_repository.dart';
import '../services/session.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'setup_admin_screen.dart';

/// Inaamua skrini ya kuonyesha:
/// hakuna mtumiaji -> setup ya Admin; hajaingia -> login; ameingia -> home.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool? _hasUser;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final has = await UserRepository.instance.hasAnyUser();
    if (mounted) setState(() => _hasUser = has);
  }

  @override
  Widget build(BuildContext context) {
    if (_hasUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_hasUser == false) {
      return SetupAdminScreen(onDone: _load);
    }
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) =>
          Session.instance.isLoggedIn ? const HomeScreen() : const LoginScreen(),
    );
  }
}

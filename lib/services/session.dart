import 'package:flutter/foundation.dart';

import '../models/app_user.dart';

/// Mtumiaji aliyeingia sasa hivi.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  AppUser? _user;
  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;

  void login(AppUser u) {
    _user = u;
    notifyListeners();
  }

  void logout() {
    _user = null;
    notifyListeners();
  }
}

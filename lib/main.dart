import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'core/app_info.dart';
import 'core/app_theme.dart';
import 'data/app_database.dart';
import 'screens/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Windows/Linux zinatumia sqflite ffi; Android inatumia sqflite ya kawaida.
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  if (Platform.isWindows) {
    await _useStableWindowsDataFolder();
  }

  await AppDatabase.instance.database;
  runApp(const CommasApp());
}

/// Windows: data iwekwe kwenye folder la kudumu (%APPDATA%\e-LAPS Commas),
/// si folder la programu. Hivyo masasisho/uninstall/reinstall HAYAFUTI data.
/// Kama kuna database ya zamani (uliyokuwa unaijaribu kwa `flutter run`),
/// inanakiliwa mara moja kwenda folder jipya.
Future<void> _useStableWindowsDataFolder() async {
  final appData = Platform.environment['APPDATA'];
  if (appData == null || appData.isEmpty) return;

  final dir = Directory(p.join(appData, 'e-LAPS Commas', 'data'));
  await dir.create(recursive: true);

  final target = File(p.join(dir.path, 'ecommas.db'));
  final old = File(p.join(Directory.current.path, '.dart_tool',
      'sqflite_common_ffi', 'databases', 'ecommas.db'));
  if (!await target.exists() && await old.exists()) {
    await old.copy(target.path);
  }

  await databaseFactory.setDatabasesPath(dir.path);
}

class CommasApp extends StatelessWidget {
  const CommasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const AuthGate(),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'data/backup_service.dart';
import 'data/cinema_repository.dart';
import 'data/cloud_sync_service.dart';
import 'data/local_database.dart';
import 'screens/home_shell.dart';
import 'state/cinema_controller.dart';
import 'theme/cinema_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load Firebase client config from gitignored .env (if present).
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // App still runs 100% locally in SQLite if .env is omitted.
  }

  final localDb = LocalDatabase.device();
  final cloudSync = await FirebaseCloudSyncService.tryCreate();
  final repository = CinemaRepository(localDb: localDb, cloudSync: cloudSync);
  final backupService = BackupService(localDb);

  final controller = CinemaController(
    repository: repository,
    backupService: backupService,
  );
  await controller.init();

  runApp(FlutterBengApp(controller: controller));
}

class FlutterBengApp extends StatelessWidget {
  const FlutterBengApp({super.key, required this.controller});

  final CinemaController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'flutter beng',
          debugShowCheckedModeBanner: false,
          theme: buildLightCinemaTheme(),
          darkTheme: buildDarkCinemaTheme(),
          themeMode: controller.themeMode,
          home: HomeShell(controller: controller),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'demo/demo_mode.dart';
import 'motion/motion.dart';
import 'screens/shell_screen.dart';
import 'services/app_settings_repository.dart';
import 'services/haptics.dart';
import 'services/task_repository.dart';
import 'services/user_profile_repository.dart';
import 'state/app_controller.dart';
import 'sync/firebase_bootstrap.dart';
import 'sync/sync_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kDemoMode) {
    // El modo demo nunca toca Firebase ni el almacenamiento real.
    runApp(MoodyDo(controller: createDemoController()));
    return;
  }
  final backend = await initFirebase();
  final storage = SharedPreferencesTaskStorage();
  final tasks = TaskRepository(storage: storage);
  final profiles = UserProfileRepository();
  runApp(
    MoodyDo(
      taskRepository: tasks,
      userProfileRepository: profiles,
      sync: SyncService(
        tasks: tasks,
        profiles: profiles,
        storage: storage,
        remote: backend?.remote,
        identity: backend?.identity,
      ),
    ),
  );
}

class MoodyDo extends StatelessWidget {
  const MoodyDo({
    super.key,
    this.taskRepository,
    this.userProfileRepository,
    this.settingsRepository,
    this.clock,
    this.controller,
    this.sync,
    this.ambientMotion = true,
  });

  final TaskRepository? taskRepository;
  final UserProfileRepository? userProfileRepository;
  final AppSettingsRepository? settingsRepository;
  final DateTime Function()? clock;

  /// Controlador ya construido (modo demo o pruebas).
  final AppController? controller;

  /// Servicio de sincronización (null en pruebas: solo local).
  final SyncService? sync;

  /// Desactiva la esfera y el fondo animados (pruebas automatizadas).
  final bool ambientMotion;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppController>(
      create: (_) =>
          controller ??
          (AppController(
            taskRepository: taskRepository,
            profileRepository: userProfileRepository,
            settingsRepository: settingsRepository,
            clock: clock,
            sync: sync,
          )..load()),
      child: MotionScope(
        ambient: ambientMotion,
        child: Selector<AppController, (ThemeMode, bool)>(
          selector: (_, controller) => (controller.themeMode, controller.hapticsEnabled),
          builder: (context, value, _) {
            final (themeMode, haptics) = value;
            Haptics.enabled = haptics;
            final font = GoogleFonts.outfit().fontFamily;
            return MaterialApp(
              title: 'MoodyDo',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(fontFamily: font),
              darkTheme: AppTheme.dark(fontFamily: font),
              themeMode: themeMode,
              home: const ShellScreen(),
            );
          },
        ),
      ),
    );
  }
}

// Qué hace: Ajustes del dispositivo y ayuda: tema, formato de hora, sonidos,
//   vibración, tutorial y configuración inicial.
// Usado por: screens/profile_screen.dart, screens/shell_screen.dart
// Depende de: screens/algorithm_tour_screen.dart, screens/onboarding_screen.dart,
//   screens/profile_screen.dart, screens/tutorial_screen.dart,
//   state/app_controller.dart, state/device_preferences.dart, theme/app_theme.dart,
//   widgets/demo_seed_section.dart, widgets/ui_kit.dart, paquete provider
// Notas: Se abre con el engranaje del Perfil.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../state/device_preferences.dart';
import '../theme/app_theme.dart';
import '../widgets/demo_seed_section.dart';
import '../widgets/ui_kit.dart';
import 'profile_screen.dart' show AccountHeader;
import 'onboarding_screen.dart';
import 'algorithm_tour_screen.dart';
import 'tutorial_screen.dart';

/// Ajustes del dispositivo y ayuda, separados del Perfil.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<DevicePreferences>();
    final controller = context.read<AppController>();
    final moody = context.moody;
    Widget label(String text) => Text(text, style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 15));
    Widget section(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MoodyCard(
        depth: 2,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            ...children,
          ],
        ),
      ),
    );
    return Scaffold(
      backgroundColor: moody.background,
      appBar: AppBar(
        backgroundColor: moody.background,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text('Cuenta y ajustes', style: AppText.sectionTitle.copyWith(color: moody.textPrimary)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            key: const ValueKey('settings-list'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              const AccountHeader(showSettings: false),
              const SizedBox(height: 12),
              section('Apariencia', [
                label('Tema'),
                const SizedBox(height: 6),
                Center(
                  child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      style: const ButtonStyle(visualDensity: VisualDensity.compact),
                      segments: const [
                        ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                        ButtonSegment(value: ThemeMode.light, label: Text('Claro')),
                        ButtonSegment(value: ThemeMode.dark, label: Text('Oscuro')),
                      ],
                      selected: {prefs.themeMode},
                      onSelectionChanged: (value) => prefs.setThemeMode(value.first),
                  ),
                ),
                const SizedBox(height: 8),
                label('Formato de hora'),
                const SizedBox(height: 6),
                Center(
                  child: SegmentedButton<bool>(
                      key: const ValueKey('time-format'),
                      showSelectedIcon: false,
                      style: const ButtonStyle(visualDensity: VisualDensity.compact),
                      segments: const [
                        ButtonSegment(value: true, label: Text('24 h')),
                        ButtonSegment(value: false, label: Text('12 h')),
                      ],
                      selected: {prefs.use24Hours},
                      onSelectionChanged: (value) async {
                        await prefs.setUse24Hours(value.first);
                        await controller.notifications?.refreshTexts(controller.tasks);
                      },
                  ),
                ),
                const SizedBox(height: 4),
              ]),
              section('Respuesta', [
                SwitchListTile(
                  key: const ValueKey('sounds-switch'),
                  contentPadding: EdgeInsets.zero,
                  title: label('Sonidos'),
                  value: prefs.soundsEnabled,
                  onChanged: prefs.setSoundsEnabled,
                ),
                SwitchListTile(
                  key: const ValueKey('haptics-switch'),
                  contentPadding: EdgeInsets.zero,
                  title: label('Vibración'),
                  value: prefs.hapticsEnabled,
                  onChanged: prefs.setHapticsEnabled,
                ),
              ]),
              section('Ayuda', [
                ListTile(
                  key: const ValueKey('settings-how'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.eco_rounded, color: AppColors.leafDeep),
                  title: label('¿Cómo funciona el algoritmo?'),
                  onTap: () => showAlgorithmTour(context),
                ),
                ListTile(
                  key: const ValueKey('repeat-tutorial'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.school_rounded, color: AppColors.electricBlue),
                  title: label('Ver el tutorial'),
                  onTap: () => showTutorial(context),
                ),
                ListTile(
                  key: const ValueKey('repeat-questionnaire'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.restart_alt_rounded, color: AppColors.electricBlue),
                  title: label('Repetir la configuración inicial'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const OnboardingScreen(editing: true)),
                  ),
                ),
              ]),
              const DemoSeedSection(),
            ],
          ),
        ),
      ),
    );
  }
}

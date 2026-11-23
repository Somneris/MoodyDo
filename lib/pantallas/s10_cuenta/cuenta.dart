// Qué hace: 10 · Cuenta y ajustes (C&A1): la cuenta, Preferencias y Más; Apariencia
//   en una ventana (C&A6).
// Usado por: pantallas/s00_lenguaje_visual/marco.dart,
//   pantallas/s09_progreso/progreso.dart
// Depende de: pantallas/s00_lenguaje_visual/aviso_breve.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s08_listas/piezas.dart,
//   pantallas/s09_progreso/progreso.dart,
//   pantallas/s10_cuenta/como_funciona_moody.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/demo.dart, pantallas/s10_cuenta/eliminar_cuenta.dart,
//   pantallas/s10_cuenta/notificaciones.dart,
//   pantallas/s10_cuenta/preferencias.dart, pantallas/s10_cuenta/sincronizar.dart,
//   pantallas/s10_cuenta/tutorial.dart, state/app_controller.dart,
//   state/device_preferences.dart, state/session_controller.dart, paquete provider
// Notas: La contraseña se cambia con un enlace al correo (C&A7): nunca pasa por la
//   app.
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';
import 'package:provider/provider.dart';

import '../../state/app_controller.dart';
import '../../state/device_preferences.dart';
import '../../state/session_controller.dart';
import '../s00_lenguaje_visual/aviso_breve.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s08_listas/piezas.dart' show ListPage;
import 'demo.dart';
import 'sincronizar.dart';
import '../s09_progreso/progreso.dart' show AccountHeader;
import 'notificaciones.dart';
import 'preferencias.dart';
import 'configuracion_inicial.dart';
import 'como_funciona_moody.dart';
import 'tutorial.dart';
import 'eliminar_cuenta.dart';

/// «Cuenta y ajustes»: la cuenta arriba, las preferencias que usa Moody y, al
/// final, «Más» (cómo funciona, tutorial, contraseña y cerrar sesión).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static String themeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Sistema',
    ThemeMode.light => 'Claro',
    ThemeMode.dark => 'Oscuro',
  };

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<DevicePreferences>();
    final controller = context.watch<AppController>();
    final session = context.watch<SessionController>();
    // `caTop('Tu cuenta')`: ‹ y el título grande sobre la luz azul.
    return ListPage(
      title: 'Tu cuenta',
      listKey: const ValueKey('settings-list'),
      children: [
        const AccountHeader(showSettings: false, compact: true),
        const _GroupLabel('Preferencias'),
        _Group(
          children: [
            for (final (key, icon, color, title, summary, onTap) in preferenceEntries(context)) SettingsRow(key: ValueKey(key), icon: icon, color: color, title: title, summary: summary, onTap: onTap),
            SettingsRow(
              key: const ValueKey('settings-notifications'),
              icon: Icons.notifications_rounded,
              color: AppColors.flame,
              title: 'Notificaciones',
              summary: controller.leads.isEmpty ? 'A la hora' : 'A la hora y ${controller.leads.map(leadLabel).join(' y ')} antes',
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationSettingsScreen())),
            ),
            SettingsRow(key: const ValueKey('settings-appearance'), icon: Icons.contrast_rounded, color: const Color(0xFF64748B), title: 'Apariencia', value: themeLabel(prefs.themeMode), onTap: () => showAppearance(context)),
            SettingsRow(
              key: const ValueKey('sounds-switch'),
              icon: Icons.music_note_rounded,
              color: const Color(0xFFC46BC0),
              title: 'Sonidos',
              trailing: Switch(value: prefs.soundsEnabled, onChanged: prefs.setSoundsEnabled),
              onTap: () => prefs.setSoundsEnabled(!prefs.soundsEnabled),
            ),
            SettingsRow(
              key: const ValueKey('haptics-switch'),
              icon: Icons.vibration_rounded,
              color: const Color(0xFF7FAE3A),
              title: 'Vibración',
              trailing: Switch(value: prefs.hapticsEnabled, onChanged: prefs.setHapticsEnabled),
              onTap: () => prefs.setHapticsEnabled(!prefs.hapticsEnabled),
            ),
          ],
        ),
        const _GroupLabel('Más'),
        _Group(
          children: [
            SettingsRow(
              key: const ValueKey('settings-how'),
              icon: Icons.help_rounded,
              color: AppColors.leafDeep,
              title: '¿Cómo funciona Moody?',
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HowMoodyWorksScreen())),
            ),
            SettingsRow(key: const ValueKey('repeat-tutorial'), icon: Icons.play_arrow_rounded, color: const Color(0xFF17A2B8), title: 'Ver el tutorial', onTap: () => showTutorial(context)),
            SettingsRow(
              key: const ValueKey('repeat-questionnaire'),
              icon: Icons.restart_alt_rounded,
              color: AppColors.electricBlue,
              title: 'Repetir la configuración inicial',
              onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const OnboardingScreen(editing: true))),
            ),
            if (!controller.isGuest && session.email != null)
              SettingsRow(key: const ValueKey('settings-password'), icon: Icons.key_rounded, color: AppColors.amber, title: 'Cambiar contraseña', onTap: () => _changePassword(context, session)),
            if (!controller.isGuest)
              SettingsRow(key: const ValueKey('profile-sign-out'), icon: Icons.logout_rounded, color: const Color(0xFF64748B), title: 'Cerrar sesión', chevron: false, onTap: () => SyncSection.confirmSignOut(context)),
          ],
        ),
        SizedBox(height: context.px(10)),
        // C&A10: aparte y en rojo, porque no se puede deshacer.
        _Group(
          children: [
            SettingsRow(
              key: const ValueKey('settings-delete'),
              icon: Icons.delete_forever_rounded,
              title: controller.isGuest ? 'Borrar mis datos' : 'Eliminar cuenta',
              summary: controller.isGuest ? 'Todo lo de este dispositivo' : 'Tu cuenta y todos tus datos',
              danger: true,
              onTap: () => openDeleteAccount(context),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const DemoSeedSection(),
      ],
    );
  }

  /// La contraseña nunca pasa por la app: Firebase envía un enlace al correo
  /// para cambiarla. Con Google se cambia en la cuenta de Google.
  static Future<void> _changePassword(BuildContext context, SessionController session) async {
    final email = session.email!;
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cambiar contraseña'),
        content: Text('Te envío un enlace a $email para que elijas una nueva. Si entras con Google, se cambia en tu cuenta de Google.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(key: const ValueKey('password-send'), onPressed: () => Navigator.pop(context, true), child: const Text('Enviar enlace')),
        ],
      ),
    );
    if (send != true || !context.mounted) return;
    try {
      await session.sendPasswordReset(email);
      if (context.mounted) showBriefNotice(context, 'Listo: revisa tu correo.');
    } catch (_) {
      if (context.mounted) showBriefNotice(context, 'No se pudo enviar. Inténtalo más tarde.', error: true);
    }
  }
}

/// C&A6: Apariencia en una ventana, sobre la cuenta: tema y formato de hora.
Future<void> showAppearance(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) {
    final prefs = context.watch<DevicePreferences>();
    final controller = context.read<AppController>();
    final moody = context.moody;
    Widget option(ThemeMode mode, IconData icon) {
      final on = prefs.themeMode == mode;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: InkWell(
            key: ValueKey('theme-${mode.name}'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => prefs.setThemeMode(mode),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: on ? AppColors.electricBlue.withValues(alpha: .14) : moody.surfaceSunken,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: on ? AppColors.electricBlue : moody.stroke, width: on ? 1.6 : 1),
              ),
              child: Column(
                children: [
                  Icon(icon, color: on ? AppColors.electricBlue : moody.textSecondary),
                  const SizedBox(height: 6),
                  Text(
                    SettingsScreen.themeLabel(mode),
                    style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: context.px(8.5)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: moody.background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
        child: Column(
          key: const ValueKey('appearance-dialog'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Apariencia',
              style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(13.1)),
            ),
            const SizedBox(height: 14),
            Row(children: [option(ThemeMode.system, Icons.contrast_rounded), option(ThemeMode.light, Icons.light_mode_rounded), option(ThemeMode.dark, Icons.dark_mode_rounded)]),
            const SizedBox(height: 16),
            Text(
              'Formato de hora',
              style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            SegmentedButton<bool>(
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
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(key: const ValueKey('appearance-close'), onPressed: () => Navigator.pop(context), child: const Text('Listo')),
            ),
          ],
        ),
      ),
    );
  },
);

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
    child: Text(
      text.toUpperCase(),
      style: AppText.caption.copyWith(color: context.moody.textMuted, fontWeight: FontWeight.w800, letterSpacing: context.px(.6), fontSize: context.px(8.5)),
    ),
  );
}


/// Un grupo de filas en una tarjeta, con separadores finos.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      clipBehavior: Clip.antiAlias,
      // `.group`: blanco y flotante en claro, como los avisos.
      decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: Superficie.sombra(context)),
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[if (i > 0) Divider(height: 1, indent: 58, color: moody.stroke), child],
        ],
      ),
    );
  }
}

/// Una fila: icono en un cuadro de color, título, resumen o valor y ›.
class SettingsRow extends StatelessWidget {
  const SettingsRow({super.key, required this.icon, required this.title, this.color = AppColors.electricBlue, this.summary, this.value, this.trailing, this.onTap, this.chevron = true, this.danger = false});

  /// En rojo: lo que no se puede deshacer (eliminar la cuenta).
  final bool danger;

  final IconData icon;
  final Color color;
  final String title;
  final String? summary;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, trailing == null ? 12 : 4, 10, trailing == null ? 12 : 4),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: (danger ? AppColors.red : color).withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 19, color: danger ? AppColors.red : color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppText.body.copyWith(color: danger ? AppColors.red : moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(9.5)),
                  ),
                  if (summary != null && summary!.isNotEmpty)
                    Text(
                      summary!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(7.9)),
                    ),
                ],
              ),
            ),
            if (value != null)
              Text(
                value!,
                style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w700),
              ),
            ?trailing,
            if (trailing == null && chevron) Icon(Icons.chevron_right_rounded, color: moody.textMuted),
          ],
        ),
      ),
    );
  }
}

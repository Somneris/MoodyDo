// Qué hace: 10 · Cuenta y ajustes (C&A1): la cuenta, Preferencias y Más; Apariencia
//   en una ventana (C&A6).
// Usado por: pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: comun/componentes/aviso_breve.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart, estado/preferencias_del_dispositivo.dart,
//   pantallas/como_funciona/pantallas/como_funciona_moody.dart,
//   pantallas/cuenta/componentes/cargar_demostracion.dart,
//   pantallas/cuenta/componentes/estado_de_sincronizacion.dart,
//   pantallas/cuenta/componentes/filas_de_ajustes.dart,
//   pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart,
//   pantallas/cuenta/pantallas/ajustes_de_notificaciones.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   sincronizacion/contrato_de_la_nube.dart, paquete provider
// Notas: La contraseña se cambia con un enlace al correo (C&A7): nunca pasa por la
//   app.
import '../../../sincronizacion/contrato_de_la_nube.dart' show IdentityException;
import '../componentes/tarjeta_de_la_cuenta.dart';
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';

import '../../../estado/controlador_de_la_app.dart';
import '../../../estado/preferencias_del_dispositivo.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../comun/componentes/aviso_breve.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/pagina_de_lista.dart' show ListPage;
import '../componentes/cargar_demostracion.dart';
import '../componentes/estado_de_sincronizacion.dart';
import 'ajustes_de_notificaciones.dart';
import 'editar_preferencias.dart';
import '../../entrada/pantallas/configuracion_inicial.dart';
import '../../como_funciona/pantallas/como_funciona_moody.dart';
import '../../entrada/pantallas/tutorial.dart';
import 'eliminar_cuenta.dart';
import '../componentes/filas_de_ajustes.dart';

/// «Cuenta y ajustes»: la cuenta arriba, las preferencias que usa Moody y, al
/// final, «Más» (cómo funciona, tutorial, contraseña y cerrar sesión).
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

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
        const AccountHeader(),
        const SettingsGroupLabel('Preferencias'),
        SettingsGroup(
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
              key: const ValueKey('time-format'),
              icon: Icons.schedule_rounded,
              color: const Color(0xFF38B6F1),
              title: 'Formato de hora',
              trailing: _HourSwitch(use24: prefs.use24Hours),
              onTap: () => _setHours(prefs, controller, !prefs.use24Hours),
            ),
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
        const SettingsGroupLabel('Más'),
        SettingsGroup(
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
              SettingsRow(
                key: const ValueKey('settings-google'),
                icon: Icons.link_rounded,
                color: const Color(0xFF4285F4),
                title: session.googleLinked ? 'Google' : 'Vincular con Google',
                value: session.googleLinked ? 'Vinculado' : null,
                chevron: !session.googleLinked,
                onTap: session.googleLinked ? () {} : () => _linkGoogle(context, session),
              ),
            if (!controller.isGuest && session.email != null && !session.usesGoogle)
              SettingsRow(key: const ValueKey('settings-password'), icon: Icons.key_rounded, color: AppColors.amber, title: 'Cambiar contraseña', onTap: () => _changePassword(context, session)),
            if (!controller.isGuest)
              SettingsRow(key: const ValueKey('profile-sign-out'), icon: Icons.logout_rounded, color: const Color(0xFF64748B), title: 'Cerrar sesión', chevron: false, onTap: () => SyncSection.confirmSignOut(context)),
          ],
        ),
        SizedBox(height: context.px(10)),
        // C&A10: aparte y en rojo, porque no se puede deshacer.
        SettingsGroup(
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

  static Future<void> _setHours(DevicePreferences prefs, AppController controller, bool value) async {
    await prefs.setUse24Hours(value);
    await controller.notifications?.refreshTexts(controller.tasks);
  }

  /// Para entrar también con Google, sin perder la contraseña.
  static Future<void> _linkGoogle(BuildContext context, SessionController session) async {
    try {
      final done = await session.linkGoogle();
      if (done && context.mounted) showBriefNotice(context, 'Listo: ya puedes entrar también con Google.');
    } on IdentityException catch (error) {
      if (context.mounted) showBriefNotice(context, error.message, error: true);
    } catch (_) {
      if (context.mounted) showBriefNotice(context, 'No se pudo vincular. Inténtalo más tarde.', error: true);
    }
  }

  /// La contraseña nunca pasa por la app: Firebase envía un enlace al correo
  /// para cambiarla.
  static Future<void> _changePassword(BuildContext context, SessionController session) async {
    final email = session.email!;
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cambiar contraseña'),
        content: Text('Te envío un enlace a $email para que elijas una nueva.'),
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

/// 24 h | 12 h: el fondo se desliza de un lado al otro.
class _HourSwitch extends StatelessWidget {
  const _HourSwitch({required this.use24});

  final bool use24;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 260));
    final width = context.px(34);
    final height = context.px(19);
    Widget side(String text, bool on) => SizedBox(
      width: width,
      height: height,
      child: Center(
        child: Text(text, style: AppText.pill.copyWith(color: on ? Colors.white : moody.textSecondary, fontSize: context.px(8.8))),
      ),
    );
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: moody.isDark ? Colors.white.withValues(alpha: .10) : const Color(0xFFE9EDF3), borderRadius: BorderRadius.circular(99)),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: duration,
            curve: Curves.easeOutCubic,
            left: use24 ? 0 : width,
            width: width,
            height: height,
            child: DecoratedBox(
              decoration: BoxDecoration(color: AppColors.electricBlue, borderRadius: BorderRadius.circular(99)),
            ),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [side('24 h', use24), side('12 h', !use24)]),
        ],
      ),
    );
  }
}

/// C&A6: Apariencia en una ventana, sobre la cuenta.
Future<void> showAppearance(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) {
    final prefs = context.watch<DevicePreferences>();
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
                    AccountScreen.themeLabel(mode),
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

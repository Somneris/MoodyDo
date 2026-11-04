// Qué hace: Sección de Perfil con el estado de la cuenta y de la sincronización.
// Usado por: screens/profile_screen.dart
// Depende de: screens/welcome_screen.dart, state/app_controller.dart,
//   state/session_controller.dart, sync/sync_service.dart, theme/app_theme.dart,
//   widgets/sheets.dart, widgets/ui_kit.dart, paquete provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/welcome_screen.dart';
import '../state/app_controller.dart';
import '../state/session_controller.dart';
import '../sync/sync_service.dart';
import '../theme/app_theme.dart';
import 'sheets.dart';
import 'ui_kit.dart';

/// Vista compacta del estado de sincronización (para el inicio).
class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final (icon, color, label) = syncView(controller);
    return Semantics(
      label: 'Estado de sincronización: $label',
      child: AnimatedSwitcher(
        duration: AppMotion.duration(context, const Duration(milliseconds: 300)),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: animation, child: child),
        ),
        child: Container(
          key: ValueKey(label),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: AppSurfaces.tonal(color, alpha: 0.14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Text(label, style: AppText.caption.copyWith(fontSize: 11, color: color)),
            ],
          ),
        ),
      ),
    );
  }

  static (IconData, Color, String) syncView(AppController controller) {
    if (controller.isGuest) return (Icons.phone_android_rounded, AppColors.moodNeutral, 'Local');
    final state = controller.syncState;
    if (state == null) return (Icons.cloud_off_rounded, AppColors.moodNeutral, 'Sin conexión a la nube');
    return switch (state.phase) {
      SyncPhase.idle || SyncPhase.syncing => (Icons.cloud_sync_rounded, AppColors.blue, 'Sincronizando'),
      SyncPhase.synced when state.pending == 0 => (Icons.cloud_done_rounded, AppColors.leaf, 'Sincronizado'),
      SyncPhase.synced => (Icons.cloud_sync_rounded, AppColors.blue, 'Sincronizando'),
      SyncPhase.offline => (Icons.cloud_queue_rounded, AppColors.amber, 'Pendiente (${state.pending})'),
      SyncPhase.error => (Icons.error_outline_rounded, AppColors.red, 'Error al sincronizar'),
    };
  }
}

/// Cuenta y sincronización en Perfil.
class SyncSection extends StatelessWidget {
  const SyncSection({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final session = context.watch<SessionController>();
    final moody = context.moody;
    final (icon, color, label) = SyncBadge.syncView(controller);
    final state = controller.syncState;

    final String title;
    final String detail;
    if (controller.isGuest) {
      title = 'Modo invitado';
      detail =
          'Tus tareas, tu perfil y tus registros se guardan solo en este dispositivo y no se envían a la nube. '
          'Si creas una cuenta o inicias sesión podrás llevarlos contigo.';
    } else {
      title = session.email ?? 'Cuenta';
      detail = switch (state?.phase) {
        SyncPhase.synced when (state?.pending ?? 0) == 0 =>
          'Todo está guardado en tu cuenta${state?.lastSyncedAt == null ? '' : ' (última vez ${TaskLabels.time(state!.lastSyncedAt!)})'}.',
        SyncPhase.offline => state?.message ?? 'Sin conexión: tus cambios se enviarán después.',
        SyncPhase.error => state?.message ?? 'No se pudo sincronizar.',
        _ => 'Sincronizando con tu cuenta…',
      };
    }

    return MoodyCard(
      key: const ValueKey('sync-section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBubble(icon: controller.isGuest ? Icons.person_outline_rounded : Icons.verified_user_rounded, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.cardTitle.copyWith(color: moody.textPrimary)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(icon, size: 14, color: color),
                        const SizedBox(width: 4),
                        Flexible(child: Text(label, style: AppText.caption.copyWith(color: color))),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(detail, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 13)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: controller.isGuest
                ? [
                    FilledButton(
                      onPressed: () => _auth(context, register: true),
                      child: const Text('Crear cuenta'),
                    ),
                    OutlinedButton(
                      onPressed: () => _auth(context, register: false),
                      child: const Text('Iniciar sesión'),
                    ),
                  ]
                : [
                    OutlinedButton.icon(
                      onPressed: state?.phase == SyncPhase.syncing ? null : controller.sync?.syncNow,
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('Sincronizar ahora'),
                    ),
                    TextButton(
                      onPressed: () => _confirmSignOut(context),
                      child: const Text('Cerrar sesión'),
                    ),
                  ],
          ),
          if (controller.isGuest && !session.firebaseConfigured)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Esta compilación no tiene Firebase configurado.',
                style: AppText.caption.copyWith(color: moody.textMuted),
              ),
            ),
        ],
      ),
    );
  }

  static Future<void> _auth(BuildContext context, {required bool register}) async {
    final navigator = Navigator.of(context);
    final session = context.read<SessionController>();
    await showMoodyDialog<void>(context, builder: (_) => AuthPanel(register: register));
    // Al entrar a una cuenta se cambia de ámbito: se vuelve al inicio, donde
    // se ofrece migrar los datos del invitado.
    if (!session.isGuest) {
      navigator.popUntil((route) => route.isFirst);
    }
  }

  static Future<void> _confirmSignOut(BuildContext context) async {
    final session = context.read<SessionController>();
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          'Tus datos quedan guardados en tu cuenta. En este dispositivo se conservan en tu espacio local y volverán al iniciar sesión de nuevo.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Cerrar sesión')),
        ],
      ),
    );
    if (confirmed != true) return;
    navigator.popUntil((route) => route.isFirst);
    await session.signOut();
  }
}

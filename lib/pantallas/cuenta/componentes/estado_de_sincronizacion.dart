// Qué hace: 10 · Crear cuenta, iniciar sesión, sincronizar y cerrar sesión.
// Usado por: pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/cuenta/pantallas/pantalla_cuenta.dart
// Depende de: comun/diseno/tema.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   sincronizacion/sincronizar.dart, paquete provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../entrada/pantallas/bienvenida_e_inicio_de_sesion.dart' as entrada;
import '../../../estado/controlador_de_la_app.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../sincronizacion/sincronizar.dart';
import '../../../comun/diseno/tema.dart';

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

/// Acciones de la cuenta que se usan desde el Perfil: entrar, crear cuenta y
/// cerrar sesión.
class SyncSection {
  SyncSection._();

  static Future<void> openAuth(BuildContext context, {required bool register}) async {
    final navigator = Navigator.of(context);
    final session = context.read<SessionController>();
    await entrada.openAuth(context, register ? entrada.AuthMode.register : entrada.AuthMode.signIn);
    // Al entrar a una cuenta se cambia de ámbito: se vuelve al inicio, donde
    // se ofrece migrar los datos del invitado.
    if (!session.isGuest || session.phase == SessionPhase.verify) {
      navigator.popUntil((route) => route.isFirst);
    }
  }

  static Future<void> confirmSignOut(BuildContext context) async {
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
    // Antes de salir se intenta enviar lo pendiente; sin conexión queda en la
    // cola local de esta cuenta y se enviará al volver a entrar.
    final sync = context.mounted ? context.read<AppController>().sync : null;
    if (sync != null) {
      try {
        await sync.flush().timeout(const Duration(seconds: 6));
      } catch (_) {}
    }
    navigator.popUntil((route) => route.isFirst);
    await session.signOut();
  }
}

// Qué hace: 10 · La cuenta: nombre, correo, sincronizar o crear la cuenta.
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   estado/controlador_de_la_app.dart, estado/controlador_de_sesion.dart,
//   pantallas/cuenta/componentes/estado_de_sincronizacion.dart,
//   servicios/formato_de_hora.dart, sincronizacion/sincronizar.dart, paquete
//   provider
import 'package:flutter/material.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../sincronizacion/sincronizar.dart';
import '../../../comun/diseno/tema.dart';
import 'estado_de_sincronizacion.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';

/// La cuenta: avatar con sincronizar, nombre, correo y estado. Va en
/// «Cuenta y ajustes».
class AccountHeader extends StatelessWidget {
  const AccountHeader({super.key});

  Future<void> _rename(BuildContext context, AppController controller) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: controller.displayName ?? ''),
    );
    if (name != null) await controller.setDisplayName(name);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final session = context.watch<SessionController>();
    final moody = context.moody;
    final name = controller.displayName?.trim();
    final hasName = name != null && name.isNotEmpty;
    final (syncIcon, syncColor, syncLabel) = SyncBadge.syncView(controller);
    final state = controller.syncState;
    final last = state?.lastSyncedAt;
    final syncing = state?.phase == SyncPhase.syncing;
      final status = controller.isGuest
          ? 'Solo en este dispositivo'
          : '$syncLabel${last == null ? '' : ' · ${TaskLabels.day(last, today: controller.now).toLowerCase()} ${TimeFormat.clock(last)}'}';
      return Container(
        key: const ValueKey('profile-header'),
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: MoodySurface.shadow(context)),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppGradients.leaf,
                    boxShadow: [BoxShadow(color: AppColors.leaf.withValues(alpha: 0.3), blurRadius: 12)],
                  ),
                  alignment: Alignment.center,
                  child: hasName
                      ? Text(name.characters.first.toUpperCase(), style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(14.4)))
                      : const Icon(Icons.person_rounded, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        key: const ValueKey('profile-name'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _rename(context, controller),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                hasName ? name : 'Añade tu nombre',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.cardTitle.copyWith(color: hasName ? moody.textPrimary : moody.textMuted, fontSize: context.px(11.2)),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.edit_rounded, size: 13, color: moody.textMuted),
                          ],
                        ),
                      ),
                      Text(
                        controller.isGuest ? 'Cuenta invitada' : (session.email ?? 'Cuenta'),
                        key: const ValueKey('profile-account'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9)),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(syncIcon, size: 12, color: syncColor),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              status,
                              key: const ValueKey('profile-sync-state'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(7.2)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!controller.isGuest)
                  IconButton(
                    key: const ValueKey('profile-sync'),
                    tooltip: 'Sincronizar',
                    onPressed: syncing ? null : controller.sync?.syncNow,
                    icon: Icon(Icons.sync_rounded, color: syncColor),
                  ),
              ],
            ),
            if (controller.isGuest)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey('guest-register'),
                        style: FilledButton.styleFrom(shape: const StadiumBorder(), backgroundColor: AppColors.electricBlue),
                        onPressed: () => SyncSection.openAuth(context, register: true),
                        child: const Text('Crear cuenta'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('guest-sign-in'),
                        style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                        onPressed: () => SyncSection.openAuth(context, register: false),
                        child: const Text('Iniciar sesión'),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ),
              ),
          ],
        ),
      );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _field = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('¿Cómo quieres que te llame?'),
    content: TextField(key: const ValueKey('name-field'), controller: _field, textCapitalization: TextCapitalization.words),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(key: const ValueKey('name-save'), onPressed: () => Navigator.pop(context, _field.text), child: const Text('Guardar')),
    ],
  );
}

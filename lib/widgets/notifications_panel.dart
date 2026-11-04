// Qué hace: Panel con el historial interno de notificaciones.
// Usado por: screens/shell_screen.dart
// Depende de: services/notification_service.dart, state/app_controller.dart,
//   theme/app_theme.dart, widgets/sheets.dart, widgets/ui_kit.dart, paquete
//   provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/notification_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'sheets.dart';
import 'ui_kit.dart';

/// Historial interno de notificaciones y estado real del soporte.
class NotificationsPanel extends StatelessWidget {
  const NotificationsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final service = context.watch<AppController>().notifications;
    final moody = context.moody;
    if (service == null) {
      return SheetScaffold(
        title: 'Notificaciones',
        icon: Icons.notifications_none_rounded,
        children: [
          Text(
            'Las notificaciones no están activas en esta sesión.',
            style: AppText.body.copyWith(color: moody.textSecondary),
          ),
        ],
      );
    }
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final history = service.history;
        return SheetScaffold(
          title: 'Notificaciones',
          subtitle: service.supported
              ? '${service.upcomingCount} aviso${service.upcomingCount == 1 ? '' : 's'} programado${service.upcomingCount == 1 ? '' : 's'}'
              : 'Solo disponibles en Android',
          icon: Icons.notifications_none_rounded,
          children: [
            if (!service.supported)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'En esta plataforma no se pueden programar avisos. En Android, MoodyDo avisa a la hora de inicio de cada tarea o evento con hora.',
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
              ),
            if (history.isEmpty)
              const EmptyState(
                icon: Icons.notifications_off_outlined,
                title: 'Sin notificaciones todavía',
                message: 'Programa una tarea o un evento con hora y aparecerá aquí.',
              )
            else
              for (final record in history) _RecordTile(record: record),
          ],
        );
      },
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record});

  final NotificationRecord record;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final (icon, color, label) = switch (record.status) {
      NotificationStatus.scheduled => (Icons.schedule_rounded, AppColors.blue, 'Programada'),
      NotificationStatus.reached => (Icons.notifications_active_outlined, AppColors.leaf, 'Enviada'),
      NotificationStatus.cancelled => (Icons.notifications_off_outlined, moody.textMuted, 'Cancelada'),
      NotificationStatus.overdueNotice => (Icons.warning_amber_rounded, AppColors.amber, 'Atrasos'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          IconBubble(icon: icon, color: color, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(record.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(color: moody.textPrimary)),
                Text(
                  '${TaskLabels.day(record.at)} · ${TaskLabels.time(record.at)}',
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
              ],
            ),
          ),
          Text(label, style: AppText.caption.copyWith(color: color)),
        ],
      ),
    );
  }
}

Future<void> showNotificationsPanel(BuildContext context) =>
    showMoodyDialog<void>(context, builder: (_) => const NotificationsPanel());

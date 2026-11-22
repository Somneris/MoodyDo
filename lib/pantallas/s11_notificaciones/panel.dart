// Qué hace: 11 · Panel de notificaciones (N1).
// Usado por: pantallas/s00_lenguaje_visual/marco.dart
// Depende de: pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, services/notification_service.dart,
//   services/time_format.dart, state/app_controller.dart, paquete provider
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';
import 'package:provider/provider.dart';

import '../../services/notification_service.dart';
import '../../services/time_format.dart';
import '../../state/app_controller.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/componentes.dart';

/// Panel lateral de notificaciones: lo que ya llegó (avisos, atrasos y logros)
/// y lo que viene. Tocar un aviso abre su actividad.
class NotificationsDrawer extends StatefulWidget {
  const NotificationsDrawer({
    super.key,
    required this.onOpenTask,
    required this.onOpenAchievements,
  });

  final ValueChanged<String> onOpenTask;
  final VoidCallback onOpenAchievements;

  @override
  State<NotificationsDrawer> createState() => _NotificationsDrawerState();
}

class _NotificationsDrawerState extends State<NotificationsDrawer> {
  /// Avisos que se mostraron mientras el panel estuvo abierto: al cerrarlo
  /// quedan como leídos.
  final _seen = <String>{};
  NotificationService? _service;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _service = context.read<AppController>().notifications;
  }

  @override
  void dispose() {
    if (_seen.isNotEmpty) _service?.markRead(_seen);
    super.dispose();
  }

  void _open(NotificationRecord record, VoidCallback action) {
    _service?.markRead([record.key]);
    action();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final service = controller.notifications;
    final onOpenTask = widget.onOpenTask;
    final onOpenAchievements = widget.onOpenAchievements;
    final moody = context.moody;
    return Drawer(
      key: const ValueKey('notifications-drawer'),
      backgroundColor: moody.background,
      width: 340,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Notificaciones',
                      style: AppText.sectionTitle.copyWith(
                        color: moody.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.close_rounded, color: moody.textSecondary),
                  ),
                ],
              ),
            ),
            Expanded(
              child: service == null
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Las notificaciones no están activas en esta sesión.',
                        style: AppText.body.copyWith(
                          color: moody.textSecondary,
                        ),
                      ),
                    )
                  : ListenableBuilder(
                      listenable: service,
                      builder: (context, _) {
                        final feed = service.feed;
                        final upcoming = service.upcoming.take(5).toList();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (feed.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Row(
                                  children: [
                                    TextButton.icon(
                                      key: const ValueKey('notifications-read'),
                                      onPressed: service.unreadCount == 0
                                          ? null
                                          : service.markAllRead,
                                      icon: const Icon(
                                        Icons.done_all_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Marcar leídas'),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      key: const ValueKey(
                                        'notifications-clear',
                                      ),
                                      tooltip: 'Limpiar historial',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: service.clearFeed,
                                      icon: Icon(
                                        Icons.delete_sweep_outlined,
                                        size: 20,
                                        color: moody.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Expanded(
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  4,
                                  14,
                                  20,
                                ),
                                children: [
                                  if (!service.supported)
                                    _Hint(
                                      text:
                                          'En este dispositivo no se entregan avisos del sistema; el historial sí se guarda.',
                                    ),
                                  if (upcoming.isNotEmpty) ...[
                                    const _Label('Próximas'),
                                    for (final record in upcoming)
                                      _Item(
                                        record: record,
                                        now: controller.now,
                                        onTap: record.taskId == null
                                            ? null
                                            : () => onOpenTask(record.taskId!),
                                      ),
                                  ],
                                  const _Label('Historial'),
                                  if (feed.isEmpty)
                                    const _Hint(
                                      text:
                                          'Aquí verás los avisos que lleguen, lo atrasado y tus logros.',
                                    )
                                  else
                                  ...[
                                    if (feed.isNotEmpty)
                                      const _Hint(text: 'Desliza un aviso hacia la derecha para quitarlo.'),
                                    for (final record in feed)
                                      Dismissible(
                                        key: ValueKey('dismiss-${record.key}'),
                                        direction: DismissDirection.startToEnd,
                                        onDismissed: (_) => service.remove(record.key),
                                        background: Container(
                                          margin: const EdgeInsets.only(bottom: 6),
                                          padding: const EdgeInsets.only(left: 18),
                                          alignment: Alignment.centerLeft,
                                          decoration: BoxDecoration(
                                            color: AppColors.red.withValues(alpha: 0.85),
                                            borderRadius: BorderRadius.circular(16),
                                          ),
                                          child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                                        ),
                                        child: Builder(
                                          builder: (context) {
                                            _seen.add(record.key);
                                            return _Item(
                                              record: record,
                                              now: controller.now,
                                              onTap: record.status == NotificationStatus.achievement
                                                  ? () => _open(record, onOpenAchievements)
                                                  : (record.taskId == null
                                                        ? () => service.markRead([record.key])
                                                        : () => _open(record, () => onOpenTask(record.taskId!))),
                                            );
                                          },
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 12, 6, 6),
    child: Text(
      text,
      style: AppText.caption.copyWith(
        color: context.moody.textSecondary,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    child: Text(
      text,
      style: AppText.caption.copyWith(color: context.moody.textSecondary),
    ),
  );
}

class _Item extends StatelessWidget {
  const _Item({required this.record, required this.now, this.onTap});

  final NotificationRecord record;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final (IconData icon, Color color) = switch (record.status) {
      NotificationStatus.achievement => (
        Icons.emoji_events_rounded,
        AppColors.amber,
      ),
      NotificationStatus.overdueNotice => (
        Icons.history_rounded,
        AppColors.flame,
      ),
      NotificationStatus.scheduled => (
        Icons.schedule_rounded,
        AppColors.electricBlue,
      ),
      _ => (Icons.notifications_active_rounded, AppColors.leafDeep),
    };
    final unread = record.isFeed && !record.read;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: unread
            ? AppColors.electricBlue.withValues(alpha: 0.06)
            : moody.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: ValueKey(
            'notice-${record.notificationId}-${record.at.millisecondsSinceEpoch}',
          ),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.14),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.title,
                        style: AppText.body.copyWith(
                          color: moody.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: context.px(9.2),
                        ),
                      ),
                      if (record.body.isNotEmpty)
                        Text(
                          record.body,
                          style: AppText.caption.copyWith(
                            color: moody.textSecondary,
                            fontSize: context.px(8.2),
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        '${TaskLabels.day(record.at, today: now)} · ${TimeFormat.clock(record.at)}',
                        style: AppText.caption.copyWith(
                          color: moody.textMuted,
                          fontSize: context.px(7.6),
                        ),
                      ),
                    ],
                  ),
                ),
                if (unread)
                  Container(
                    margin: const EdgeInsets.only(top: 4, left: 6),
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.electricBlue,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

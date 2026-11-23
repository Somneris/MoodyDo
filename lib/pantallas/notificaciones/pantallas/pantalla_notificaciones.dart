// Qué hace: 11 · Panel de notificaciones (N1): «Por hacer» (atrasadas, sin marcar,
//   próximas y avisos que llegaron) e «Ideas de Moody» (hallazgos y logros), cada
//   una con «Marcar como leídas».
// Usado por: pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: algoritmo/lo_que_encontre.dart,
//   comun/componentes/hoja_de_actividades.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, estado/controlador_de_la_app.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   servicios/formato_de_hora.dart, servicios/notificaciones_del_sistema.dart,
//   paquete provider
// Notas: «Por hacer» se limpia sola al resolver; las ideas no se borran.
import 'package:flutter/material.dart';
import '../../../comun/componentes/pagina_de_lista.dart' show ListPage;
import '../../completar/pantallas/lista_de_atrasadas.dart';

import '../../../comun/componentes/hoja_de_actividades.dart' show shortMoment;

import '../../progreso/componentes/lo_que_encontre.dart' show runModuleAction;

import '../../../algoritmo/lo_que_encontre.dart';

import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';

import '../../../servicios/notificaciones_del_sistema.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';

/// N1 · La página de notificaciones: lo que ya llegó (avisos, atrasos y logros)
/// y lo que viene. Tocar un aviso abre su actividad.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.onOpenTask, required this.onOpenAchievements});

  final ValueChanged<String> onOpenTask;
  final VoidCallback onOpenAchievements;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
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
    return ListPage(
      key: const ValueKey('notifications-page'),
      title: 'Notificaciones',
      children: [
        service == null
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text('Las notificaciones no están activas en esta sesión.', style: AppText.body.copyWith(color: moody.textSecondary)),
                    )
                  : ListenableBuilder(
                      listenable: service,
                      builder: (context, _) {
                        final now = controller.now;
                        final today = DateTime(now.year, now.month, now.day);
                        // «Por hacer»: lo que pide algo de ti ahora. Se limpia
                        // sola al abrir o resolver.
                        final overdue = controller.tasks.where((t) => !t.isNote && controller.isPastDue(t)).toList();
                        final unmarked = [
                          for (final t in controller.tasks)
                            if (t.isActive &&
                                !t.allDay &&
                                t.scheduledStart != null &&
                                t.scheduledEnd != null &&
                                DateUtils.isSameDay(t.scheduledStart, today) &&
                                t.scheduledEnd!.add(const Duration(hours: 1)).isBefore(now) &&
                                !controller.isPastDue(t))
                              t,
                        ];
                        // Solo los avisos de inicio (no los de marcar ni los agrupados).
                        final upcoming = service.upcoming.where((r) => r.taskId != null && r.notificationId == NotificationService.idFor(r.taskId!)).take(2).toList();
                        // Lo atrasado ya va arriba, en vivo: su aviso no se repite.
                        // Solo lo de hoy que aún pide algo, una vez por actividad: lo
                        // hecho, lo viejo y lo que ya está arriba no se repite.
                        final shownTasks = {for (final t in unmarked) t.id, for (final r in upcoming) r.taskId};
                        final arrived = <NotificationRecord>[
                          for (final r in service.feed)
                            if (r.status != NotificationStatus.achievement &&
                                DateUtils.isSameDay(r.at, today) &&
                                !(r.status == NotificationStatus.overdueNotice && overdue.isNotEmpty) &&
                                (r.taskId == null || ((controller.taskById(r.taskId)?.isActive ?? false) && shownTasks.add(r.taskId))))
                              r,
                        ].take(4).toList();
                        // «Ideas de Moody»: lo que encontré y los logros. No se borra.
                        final ideas = controller.moodyIdeas ? controller.ideas : const <ProgressModule>[];
                        final achievements = service.feed.where((r) => r.status == NotificationStatus.achievement && now.difference(r.at).inDays < 7).take(2).toList();
                        Widget head(String title, {VoidCallback? onRead, Key? key}) => Padding(
                          padding: EdgeInsets.fromLTRB(4, context.px(12), 0, context.px(2)),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(13)),
                                ),
                              ),
                              if (onRead != null)
                                TextButton(
                                  key: key,
                                  onPressed: onRead,
                                  child: Text(
                                    'Marcar como leídas',
                                    style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10)),
                                  ),
                                ),
                            ],
                          ),
                        );
                        Widget row(IconData icon, Color color, String title, String line, {bool unread = false, bool ring = false, VoidCallback? onTap, Key? key}) => InkWell(
                          key: key,
                          onTap: onTap,
                          child: Container(
                            padding: EdgeInsets.symmetric(vertical: context.px(7)),
                            decoration: BoxDecoration(
                              border: Border(bottom: BorderSide(color: moody.textPrimary.withValues(alpha: .08))),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: context.px(26),
                                  height: context.px(26),
                                  // Lo importante lleva un aro.
                                  decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .14), border: ring ? Border.all(color: AppColors.amber, width: 1.6) : null),
                                  child: Icon(icon, size: context.px(13), color: color),
                                ),
                                SizedBox(width: context.px(9)),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11)),
                                      ),
                                      Text(
                                        line,
                                        style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10)),
                                      ),
                                    ],
                                  ),
                                ),
                                if (unread)
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.electricBlue),
                                  ),
                              ],
                            ),
                          ),
                        );
                        final todo = <Widget>[
                          if (overdue.isNotEmpty)
                            row(
                              Icons.warning_amber_rounded,
                              AppColors.amber,
                              overdue.length == 1 ? 'Tienes 1 actividad atrasada' : 'Tienes ${overdue.length} actividades atrasadas',
                              'Resolver ›',
                              ring: true,
                              key: const ValueKey('todo-overdue'),
                              onTap: () => resolveOverdueList(context),
                            ),
                          for (final t in unmarked)
                            row(
                              Icons.check_rounded,
                              AppColors.leaf,
                              '${t.title} sigue sin marcar',
                              'Hoy ${TimeFormat.clock(t.scheduledStart!)} · ¿La hiciste? ›',
                              ring: true,
                              key: ValueKey('todo-unmarked-${t.id}'),
                              onTap: () => onOpenTask(t.id!),
                            ),
                          for (final record in upcoming)
                            row(
                              Icons.alarm_rounded,
                              AppColors.electricBlue,
                              record.title,
                              '${record.body} · ${_inMinutes(record.at, now)}',
                              onTap: record.taskId == null ? null : () => onOpenTask(record.taskId!),
                            ),
                          for (final record in arrived)
                            Dismissible(
                              key: ValueKey('dismiss-${record.key}'),
                              direction: DismissDirection.startToEnd,
                              onDismissed: (_) => service.remove(record.key),
                              child: Builder(
                                builder: (context) {
                                  _seen.add(record.key);
                                  return row(
                                    record.status == NotificationStatus.overdueNotice ? Icons.warning_amber_rounded : Icons.notifications_rounded,
                                    record.status == NotificationStatus.overdueNotice ? AppColors.amber : AppColors.electricBlue,
                                    record.title,
                                    '${shortMoment(record.at, today: now)} · ${record.body}',
                                    unread: !record.read,
                                    onTap: record.taskId == null ? () => service.markRead([record.key]) : () => _open(record, () => onOpenTask(record.taskId!)),
                                  );
                                },
                              ),
                            ),
                        ];
                        final ideaRows = <Widget>[
                          for (final module in ideas.take(3))
                            row(
                              Icons.eco_rounded,
                              AppColors.leafDeep,
                              module.big ?? module.title,
                              '${module.title} · ${module.actionLabel ?? 'Ver la idea'} ›',
                              key: ValueKey('idea-${module.code}'),
                              onTap: () => runModuleAction(context, module),
                            ),
                          for (final record in achievements)
                            Builder(
                              builder: (context) {
                                _seen.add(record.key);
                                return row(
                                  Icons.emoji_events_rounded,
                                  AppColors.flame,
                                  record.title,
                                  '${shortMoment(record.at, today: now)} · Ver tus logros ›',
                                  unread: !record.read,
                                  onTap: () => _open(record, onOpenAchievements),
                                );
                              },
                            ),
                        ];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!service.supported) const _Hint(text: 'En este dispositivo no se entregan avisos del sistema; el historial sí se guarda.'),
                            head('Por hacer', key: const ValueKey('notifications-read'), onRead: arrived.any((r) => !r.read) ? () => service.markRead([for (final r in arrived) r.key]) : null),
                            if (todo.isEmpty) const _Hint(text: 'Nada pendiente. Aquí verás lo atrasado, lo que falta marcar y lo próximo.') else ...todo,
                            head('Ideas de Moody', key: const ValueKey('ideas-read'), onRead: achievements.any((r) => !r.read) ? () => service.markRead([for (final r in achievements) r.key]) : null),
                            if (ideaRows.isEmpty)
                              _Hint(text: controller.moodyIdeas ? 'Cuando encuentre algo en tus datos, te lo cuento aquí.' : 'Las ideas de Moody están apagadas en Cuenta y ajustes › Notificaciones.')
                            else
                              ...ideaRows,
                          ],
                        );
                      },
                    ),
      ],
    );
  }

  static String _inMinutes(DateTime at, DateTime now) {
    final minutes = at.difference(now).inMinutes;
    if (minutes < 60) return 'en $minutes min';
    if (minutes < 24 * 60) return 'en ${minutes ~/ 60} h';
    return TimeFormat.clock(at);
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    child: Text(text, style: AppText.caption.copyWith(color: context.moody.textSecondary)),
  );
}

// Qué hace: 8 · Una lista de actividades en una hoja.
// Usado por: pantallas/s08_listas/listas.dart,
//   pantallas/s09_progreso/indicadores.dart, pantallas/s09_progreso/modulos.dart,
//   pantallas/s09_progreso/progreso.dart, pantallas/s09_progreso/racha.dart,
//   pantallas/s11_notificaciones/panel.dart
// Depende de: models/task.dart, models/user_profile.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart,
//   pantallas/s00_lenguaje_visual/ventanas.dart, services/time_format.dart
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';

import '../../models/task.dart';
import '../../models/user_profile.dart';
import '../../services/time_format.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/ventanas.dart';
import '../s00_lenguaje_visual/componentes.dart';

/// Una actividad que justifica una cifra del Perfil.
class ActivityEntry {
  const ActivityEntry({required this.title, required this.detail, this.category, this.task, this.icon});

  /// Desde una tarea, con [detail] como explicación breve.
  ActivityEntry.task(Task this.task, {required this.detail, this.icon}) : title = task.title, category = task.category;

  /// Desde un registro de algo ya eliminado (no se puede abrir).
  ActivityEntry.record(ActivityRecord record, {required this.detail, this.icon})
    : title = record.title,
      category = record.category,
      task = null;

  final String title;
  final String detail;
  final String? category;
  final Task? task;
  final IconData? icon;
}

/// Fecha y hora cortas para las listas.
String shortMoment(DateTime moment, {DateTime? today}) => '${TaskLabels.day(moment, today: today)} · ${TimeFormat.clock(moment)}';

/// Lista de actividades agrupada en secciones. Tocar una actividad abre su
/// detalle con [onOpen].
Future<void> showActivityList(
  BuildContext context, {
  required String title,
  String? explanation,
  required List<(String, List<ActivityEntry>)> sections,
  required void Function(Task task) onOpen,
  String empty = 'Aún no hay actividades que mostrar.',
  Widget Function(BuildContext sheetContext)? trailing,
  Widget? summary,
  bool collapsed = false,
}) => showMoodySheet<void>(
  context,
  builder: (sheetContext) {
    final moody = sheetContext.moody;
    final visible = sections.where((section) => section.$2.isNotEmpty).toList();
    return SheetScaffold(
      title: title,
      subtitle: explanation,
      children: [
        ?summary,
        if (summary != null) const SizedBox(height: 10),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              empty,
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: moody.textSecondary),
            ),
          ),
        for (final (name, entries) in visible)
          if (collapsed)
            Theme(
              data: Theme.of(sheetContext).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: ValueKey('section-$name'),
                tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                childrenPadding: EdgeInsets.zero,
                title: Text(name, style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(9.8))),
                trailing: Text('${entries.length}', style: AppText.pill.copyWith(color: moody.textSecondary)),
                children: [for (final entry in entries) _entryTile(sheetContext, entry, onOpen)],
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(name, style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(9.8))),
                  ),
                  Text('${entries.length}', style: AppText.pill.copyWith(color: moody.textSecondary)),
                ],
              ),
            ),
            for (final entry in entries) _entryTile(sheetContext, entry, onOpen),
          ],
        if (trailing != null) Center(child: trailing(sheetContext)),
      ],
    );
  },
);

Widget _entryTile(BuildContext context, ActivityEntry entry, void Function(Task task) onOpen) => Padding(
  padding: const EdgeInsets.only(bottom: 6),
  child: Material(
    color: context.moody.surfaceSunken,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: entry.task == null
          ? null
          : () {
              Navigator.of(context).pop();
              onOpen(entry.task!);
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(shape: BoxShape.circle, color: TaskLabels.categoryColor(entry.category).withValues(alpha: 0.16)),
              child: Icon(entry.icon ?? TaskLabels.categoryIcon(entry.category), size: 16, color: TaskLabels.categoryColor(entry.category)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(color: context.moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(9.2)),
                  ),
                  Text(entry.detail, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontSize: context.px(7.9))),
                ],
              ),
            ),
            if (entry.task != null) Icon(Icons.chevron_right_rounded, size: 18, color: context.moody.textMuted),
          ],
        ),
      ),
    ),
  ),
);

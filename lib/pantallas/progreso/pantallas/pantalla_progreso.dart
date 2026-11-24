// Qué hace: 9 · Progreso (PR1–PR7): la calidad arriba, la racha y el cumplimiento,
//   «Lo que encontré» y los logros.
// Usado por: pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: algoritmo/indicadores_de_progreso.dart,
//   algoritmo/lo_que_encontre.dart, comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/hoja_de_actividades.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart,
//   pantallas/progreso/componentes/indicadores_principales.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/componentes/resumen_de_calidad.dart,
//   pantallas/progreso/componentes/tarjeta_lo_que_encontre.dart,
//   pantallas/progreso/pantallas/pagina_de_indicador.dart,
//   pantallas/progreso/pantallas/tu_racha.dart, servicios/formato_de_hora.dart,
//   paquete provider
// Notas: Las preferencias se editan desde «Cuenta y ajustes» (sección 10).
import '../../../comun/diseno/escala.dart';
import '../componentes/tarjeta_lo_que_encontre.dart';
import 'package:flutter/material.dart';

import '../../../algoritmo/lo_que_encontre.dart';
import '../componentes/lo_que_encontre.dart';

import 'package:provider/provider.dart';

import '../../../algoritmo/indicadores_de_progreso.dart';
import '../../../modelos/actividad.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/hoja_de_actividades.dart';
import '../componentes/indicadores_principales.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/navegacion/flujos.dart';
import 'pagina_de_indicador.dart';
import 'tu_racha.dart';
import '../componentes/resumen_de_calidad.dart';

const _weekdayNames = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

String _percent(double? rate) => rate == null ? '—' : '${(rate * 100).round()} %';

/// Perfil: quién eres, cómo vas y lo que configuraste. Cada cifra abre las
/// actividades que la justifican.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, this.onColor});

  /// El color del estado, para la luz de arriba.
  final ValueChanged<Color>? onColor;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  /// Últimos 30 días en lugar de esta semana.
  bool _month = false;
  Color? _color;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final indicators = ProfileIndicators.compute(tasks: controller.tasks, profile: controller.profile, now: controller.now, month: _month);
    // PM1–PM9: los módulos de «Lo que encontré», con datos reales.
    final (ready, resolved, usedDays) = ProgressModules.readiness(controller.tasks, controller.now);
    final modules = const ProgressModules().compute(
      tasks: controller.tasks,
      profile: controller.profile,
      now: controller.now,
      days: _month ? 30 : 7,
      sleepPlans: controller.sleepPlansRecent,
      marks: controller.markStats(_month ? 30 : 14),
      markReminderOn: controller.markReminderOn,
    );
    final found = [
      ...modules.where((m) => !m.good && m.code != 'PM9'),
      ...modules.where((m) => m.good && m.code != 'PM9'),
    ];
    final record = modules.where((m) => m.code == 'PM9').firstOrNull;
    final color = qualityColor(ready ? indicators.quality.label : null, context.moody.isDark);
    if (color != _color) {
      _color = color;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onColor?.call(color));
    }
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            key: const ValueKey('profile-scroll'),
            padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              PeriodChips(month: _month, onChanged: (month) => setState(() => _month = month)),
              _Indicators(indicators: indicators, month: _month, ready: ready, onMonth: (month) => setState(() => _month = month)),
              const SizedBox(height: 18),
              if (!ready)
                ModulesNeedData(resolved: resolved, days: usedDays)
              else if (found.isNotEmpty)
                ModulesCarousel(key: const ValueKey('moody-says'), modules: found),
              if (record != null && ready) ...[const SizedBox(height: 14), ModuleCard(key: const ValueKey('module-record'), module: record)],
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Encabezado
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Tres indicadores
// -----------------------------------------------------------------------------

class _Indicators extends StatelessWidget {
  const _Indicators({required this.indicators, required this.ready, required this.onMonth, this.month = false});

  final ValueChanged<bool> onMonth;

  /// Ya hay datos suficientes; si no, Moody todavía está conociendo.
  final bool ready;

  final ProfileIndicators indicators;
  final bool month;

  void _open(BuildContext context, Task task) => AppFlows.openTask(context, task);

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final today = controller.now;
    final quality = indicators.quality;
    final weekly = indicators.weekly;
    final streak = controller.streak;
    void openQuality() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => QualityPage(month: month, onMonth: onMonth)));
    void openStreak() => openStreakPage(context);
    // Últimos 30 días: lo completado de lo planificado.
    final since = today.subtract(const Duration(days: 30));
    final planned = controller.tasks
        .where(
          (t) =>
              !t.isNote &&
              t.scheduledDate != null &&
              !t.scheduledDate!.isBefore(DateTime(since.year, since.month, since.day)) &&
              t.scheduledDate!.isBefore(today) &&
              t.resolution != TaskResolution.cancelled,
        )
        .toList();
    final monthDone = planned.where((t) => t.isCompleted).length;
    final monthRate = planned.isEmpty ? null : monthDone / planned.length;
    void openWeek() => _page(
      context,
      title: month ? 'Últimos 30 días' : 'Esta semana',
      icon: Icons.calendar_month_rounded,
      color: qualityColor(ready ? rateWord(month ? monthRate : weekly.rate) : null, context.moody.isDark),
      value: _percent(month ? monthRate : weekly.rate),
      label: month ? 'Cumplimiento del mes' : 'Cumplimiento semanal',
      explanation: month
          ? (planned.isEmpty ? 'Aún no hay actividades en estos días.' : 'Completaste $monthDone de ${planned.length} actividades en los últimos 30 días.')
          : weekly.total == 0
          ? 'Aún no hay actividades esta semana.'
          : 'Completaste ${weekly.completed.length} de ${weekly.total} actividades desde el lunes.',
      onOpen: (task) => _open(context, task),
      empty: month ? 'Aún no hay actividades en estos días.' : 'Aún no hay actividades esta semana.',
      collapsed: month,
      sections: month ? [
        ('Completadas', [for (final task in planned.where((t) => t.isCompleted)) ActivityEntry.task(task, detail: 'Era para ${_plannedLabel(task, today)}')]),
        ('Pendientes', [for (final task in planned.where((t) => !t.isCompleted)) ActivityEntry.task(task, detail: 'Era para ${_plannedLabel(task, today)}')]),
      ] : [
        for (final entry in weekly.byDay.entries)
          (
            '${_weekdayNames[entry.key.weekday - 1]} ${entry.key.day}',
            [for (final task in entry.value) ActivityEntry.task(task, detail: 'Completada a las ${TimeFormat.clock(task.completedAt!)}')],
          ),
        ('Pendientes', [for (final task in weekly.pending) ActivityEntry.task(task, detail: 'Era para ${_plannedLabel(task, today)}')]),
      ],
    );
    return Column(
      children: [
        MainIndicator(
          label: ready ? quality.label : null,
          emptyWord: ready ? 'Sin datos aún' : 'Conociéndote',
          verdict: quality.total == 0 || !ready
              ? TextSpan(text: ready ? 'Aún no hay nada que evaluar ${month ? 'en estos días' : 'esta semana'}.' : 'Pronto podré decirte cómo vas.')
              : TextSpan(
                  children: [
                    const TextSpan(text: 'Cumpliste '),
                    TextSpan(
                      text: '${quality.onPlan.length} de ${quality.total}',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const TextSpan(text: ' como las planeaste'),
                  ],
                ),
          onTap: openQuality,
          compare: ready ? (compareWithBefore(controller.tasks, today, month: month), month ? 'el mes pasado' : 'la semana pasada') : null,
        ),
        const SizedBox(height: 14),
        Stack(
          children: [
            // Las dos luces, debajo de las dos tarjetas.
            Positioned.fill(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, shadow) in [SideIndicator.lightOf(context, AppColors.flame, off: streak.currentStreak == 0, flame: true), SideIndicator.lightOf(context, qualityColor(rateWord(month ? monthRate : weekly.rate), context.moody.isDark), off: !ready || (month ? monthRate : weekly.rate) == null)].indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.px(18)), boxShadow: shadow),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SideIndicator(
                  key: const ValueKey('profile-streak'),
                  icon: Icons.local_fire_department_rounded,
                  color: AppColors.flame,
                  word: '${streak.currentStreak} ${streak.currentStreak == 1 ? 'día' : 'días'}',
                  detail: streak.bestStreak > streak.currentStreak
                      ? 'tu mejor: ${streak.bestStreak}'
                      : (streak.currentStreak > 0 ? '¡tu mejor racha!' : 'completa algo hoy'),
                  label: 'Racha',
                  flame: true,
                  glow: false,
                  off: streak.currentStreak == 0,
                  onTap: openStreak,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SideIndicator(
                  key: const ValueKey('indicator-week'),
                  glow: false,
                  icon: Icons.calendar_month_rounded,
                  color: qualityColor(rateWord(month ? monthRate : weekly.rate), context.moody.isDark),
                  word: ready || (month ? monthRate : weekly.rate) == null ? rateWord(month ? monthRate : weekly.rate) : 'Conociéndote',
                  detail: month
                      ? (planned.isEmpty ? 'aún sin datos' : '$monthDone de ${planned.length}')
                      : (weekly.total == 0 ? 'aún sin datos' : '${weekly.completed.length} de ${weekly.total}'),
                  label: month ? 'Cumplimiento del mes' : 'Cumplimiento semanal',
                  off: !ready || (month ? monthRate : weekly.rate) == null,
                  onTap: openWeek,
                ),
              ),
            ],
          ),
        ),
          ],
        ),
      ],
    );
  }
}

String _plannedLabel(Task task, DateTime today) {
  final start = task.scheduledStart;
  if (start != null) return shortMoment(start, today: today).toLowerCase();
  final date = task.scheduledDate;
  return date == null ? 'sin fecha' : TaskLabels.day(date, today: today).toLowerCase();
}

String _movedDetail(Task task, DateTime today) {
  final original = task.originalScheduledStart;
  final current = task.scheduledStart;
  final times = task.rescheduleCount + task.reagendaCount;
  final count = times == 1 ? 'Se movió 1 vez' : 'Se movió $times veces';
  if (original != null && current != null && original != current) {
    return '$count: de ${shortMoment(original, today: today).toLowerCase()} a ${shortMoment(current, today: today).toLowerCase()}';
  }
  return count;
}

/// Abre la página completa de un indicador.
void _page(
  BuildContext context, {
  required String title,
  required IconData icon,
  required Color color,
  required String value,
  required String label,
  required List<(String, List<ActivityEntry>)> sections,
  required void Function(Task task) onOpen,
  String? explanation,
  Widget? summary,
  bool collapsed = false,
  String empty = 'Aún no hay actividades que mostrar.',
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => IndicatorPage(
      title: title,
      icon: icon,
      color: color,
      value: value,
      label: label,
      explanation: explanation,
      summary: summary,
      sections: sections,
      onOpen: onOpen,
      collapsed: collapsed,
      empty: empty,
    ),
  ),
);

/// PI1 · Calidad de planificación, de la semana o de los últimos 30 días, con
/// la comparación detallada al final.
class QualityPage extends StatefulWidget {
  const QualityPage({super.key, required this.month, required this.onMonth});

  final bool month;
  final ValueChanged<bool> onMonth;

  @override
  State<QualityPage> createState() => _QualityPageState();
}

class _QualityPageState extends State<QualityPage> {
  late bool _month = widget.month;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final today = controller.now;
    final (ready, _, _) = ProgressModules.readiness(controller.tasks, today);
    final quality = ProfileIndicators.compute(tasks: controller.tasks, profile: controller.profile, now: today, month: _month).quality;
    final label = ready ? quality.label : null;
    final period = _month ? 'en los últimos 30 días' : 'esta semana';
    final comparison = periodComparison(controller.tasks, today, month: _month);
    return IndicatorPage(
      title: 'Calidad de planificación',
      icon: qualityFace(label),
      color: qualityColor(label, context.moody.isDark),
      value: label ?? (ready ? 'Sin datos aún' : 'Conociéndote'),
      label: 'Calidad de planificación',
      header: PeriodChips(
        month: _month,
        onChanged: (month) {
          setState(() => _month = month);
          widget.onMonth(month);
        },
      ),
      explanation: quality.total == 0 ? 'Cuánto de lo que planificaste ocurrió como estaba previsto. Aún no hay datos $period.' : 'Cuánto de lo que planificaste $period ocurrió como estaba previsto.',
      compare: ready ? ComparePill(key: const ValueKey('quality-page-compare'), change: compareWithBefore(controller.tasks, today, month: _month), period: _month ? 'el mes pasado' : 'la semana pasada', label: label) : null,
      collapsed: true,
      summary: QualitySummary(quality: quality),
      trailing: ready ? (_) => QualityComparison(current: comparison.$1, before: comparison.$2, month: _month) : null,
      onOpen: (task) => AppFlows.openTask(context, task),
      empty: 'Cuando completes, muevas o elimines actividades planificadas, aparecerán aquí.',
      sections: [
        (
          'Según lo planificado',
          [for (final task in quality.onPlan) ActivityEntry.task(task, detail: 'Completada ${shortMoment(task.completedAt!, today: today).toLowerCase()}')],
        ),
        ('Reprogramadas', [for (final task in quality.rescheduled) ActivityEntry.task(task, detail: _movedDetail(task, today))]),
        ('No realizadas', [for (final task in quality.notDone) ActivityEntry.task(task, detail: 'Planificada ${_plannedLabel(task, today)}')]),
        (
          'Eliminadas',
          [
            for (final record in quality.deleted.reversed)
              ActivityEntry.record(record, detail: 'Eliminada ${shortMoment(record.at, today: today).toLowerCase()}'),
          ],
        ),
      ],
    );
  }
}

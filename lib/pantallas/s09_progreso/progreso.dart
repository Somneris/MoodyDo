// Qué hace: 9 · Progreso (PR1–PR7): la calidad arriba, la racha y el cumplimiento,
//   «Lo que encontré» y los logros.
// Usado por: pantallas/s00_lenguaje_visual/marco.dart,
//   pantallas/s10_cuenta/cuenta.dart
// Depende de: algorithm/profile_indicators.dart, algorithm/progress_modules.dart,
//   models/task.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s08_listas/hoja_lista.dart,
//   pantallas/s09_progreso/indicadores.dart, pantallas/s09_progreso/modulos.dart,
//   pantallas/s09_progreso/partes.dart, pantallas/s09_progreso/racha.dart,
//   pantallas/s10_cuenta/cuenta.dart, pantallas/s10_cuenta/sincronizar.dart,
//   services/time_format.dart, state/app_controller.dart,
//   state/session_controller.dart, sync/sync_service.dart, paquete provider
// Notas: Las preferencias se editan desde «Cuenta y ajustes» (sección 10).
import 'package:flutter/material.dart';

import '../../algorithm/progress_modules.dart';
import 'modulos.dart';
import '../s00_lenguaje_visual/superficie.dart';

import '../s00_lenguaje_visual/escala.dart';
import 'package:provider/provider.dart';

import '../../algorithm/profile_indicators.dart';
import '../../models/task.dart';
import '../../services/time_format.dart';
import '../../state/app_controller.dart';
import '../../state/session_controller.dart';
import '../../sync/sync_service.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s08_listas/hoja_lista.dart';
import 'partes.dart';
import '../s10_cuenta/sincronizar.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../flujos.dart';
import 'indicadores.dart';
import '../s10_cuenta/cuenta.dart';
import 'racha.dart';

const _weekdayNames = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

String _percent(double? rate) => rate == null ? '—' : '${(rate * 100).round()} %';

/// Perfil: quién eres, cómo vas y lo que configuraste. Cada cifra abre las
/// actividades que la justifican.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// Últimos 30 días en lugar de esta semana.
  bool _month = false;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final indicators = ProfileIndicators.compute(tasks: controller.tasks, profile: controller.profile, now: controller.now);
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
              _Indicators(indicators: indicators, month: _month),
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

/// La cuenta: avatar con sincronizar, nombre, correo y estado. Va en
/// «Cuenta y ajustes».
class AccountHeader extends StatelessWidget {
  const AccountHeader({super.key, this.showSettings = true, this.compact = false});

  /// El engranaje que abre los ajustes (no hace falta dentro de ellos).
  final bool showSettings;

  /// Una tarjeta en fila, como en «Cuenta y ajustes»: cerrar sesión va abajo,
  /// en «Más».
  final bool compact;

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
    if (compact) {
      final status = controller.isGuest
          ? 'Solo en este dispositivo'
          : '$syncLabel${last == null ? '' : ' · ${TaskLabels.day(last, today: controller.now).toLowerCase()} ${TimeFormat.clock(last)}'}';
      return Container(
        key: const ValueKey('profile-header'),
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: Superficie.sombra(context)),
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
    return Padding(
      key: const ValueKey('profile-header'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 4),
                // El avatar al centro; sincronizar es un botón pequeño a su lado.
                SizedBox(
                  width: 140,
                  height: 76,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppGradients.leaf,
                          boxShadow: [BoxShadow(color: AppColors.leaf.withValues(alpha: 0.35), blurRadius: 18, spreadRadius: 1)],
                        ),
                        alignment: Alignment.center,
                        child: hasName
                            ? Text(name.characters.first.toUpperCase(), style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(19.7)))
                            : const Icon(Icons.person_rounded, color: Colors.white, size: 36),
                      ),
                      if (!controller.isGuest)
                        Positioned(
                          right: 14,
                          bottom: 0,
                          child: Material(
                            color: moody.surface,
                            shape: const CircleBorder(),
                            elevation: 2,
                            child: IconButton(
                              key: const ValueKey('profile-sync'),
                              tooltip: 'Sincronizar',
                              visualDensity: VisualDensity.compact,
                              iconSize: 18,
                              onPressed: syncing ? null : controller.sync?.syncNow,
                              icon: Icon(Icons.sync_rounded, color: syncColor),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  key: const ValueKey('profile-name'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _rename(context, controller),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            hasName ? name : 'Añade tu nombre',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.headline.copyWith(color: hasName ? moody.textPrimary : moody.textMuted, fontSize: context.px(13.8)),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.edit_rounded, size: 14, color: moody.textMuted),
                      ],
                    ),
                  ),
                ),
                Text(
                  controller.isGuest ? 'Cuenta invitada' : (session.email ?? 'Cuenta'),
                  key: const ValueKey('profile-account'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
                const SizedBox(height: 6),
                // Estado de la sincronización: algo pequeño.
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: syncColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(syncIcon, size: 12, color: syncColor),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          controller.isGuest
                              ? 'Solo en este dispositivo'
                              : '$syncLabel${last == null ? '' : ' · ${TaskLabels.day(last, today: controller.now).toLowerCase()} ${TimeFormat.clock(last)}'}',
                          key: const ValueKey('profile-sync-state'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.2)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  children: controller.isGuest
                      ? [
                          TextButton(
                            key: const ValueKey('guest-register'),
                            onPressed: () => SyncSection.openAuth(context, register: true),
                            child: const Text('Crear cuenta'),
                          ),
                          TextButton(
                            key: const ValueKey('guest-sign-in'),
                            onPressed: () => SyncSection.openAuth(context, register: false),
                            child: const Text('Iniciar sesión'),
                          ),
                        ]
                      : [
                          OutlinedButton.icon(
                            key: const ValueKey('profile-sign-out'),
                            onPressed: () => SyncSection.confirmSignOut(context),
                            icon: const Icon(Icons.logout_rounded, size: 16),
                            label: const Text('Cerrar sesión'),
                          ),
                        ],
                ),
              ],
            ),
          ),
          if (showSettings)
            Positioned(
              right: 0,
              top: 0,
              child: IconButton(
                key: const ValueKey('profile-settings'),
                tooltip: 'Ajustes',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
                icon: Icon(Icons.settings_rounded, color: moody.textSecondary),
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

// -----------------------------------------------------------------------------
// Tres indicadores
// -----------------------------------------------------------------------------

class _Indicators extends StatelessWidget {
  const _Indicators({required this.indicators, this.month = false});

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
    void openQuality() => _page(
      context,
      title: 'Calidad de planificación',
      icon: Icons.verified_rounded,
      color: AppColors.electricBlue,
      value: quality.label ?? '—',
      label: 'Calidad de planificación',
      explanation: quality.total == 0
          ? 'Cuánto de lo que planificaste ocurrió como estaba previsto. Aún no hay datos.'
          : 'Cuánto de lo que planificaste en los últimos 30 días ocurrió como estaba previsto.',
      collapsed: true,
      summary: _QualitySummary(quality: quality),
      onOpen: (task) => _open(context, task),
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
    void openStreak() => openStreakPage(context);
    void openWeek() => _page(
      context,
      title: 'Esta semana',
      icon: Icons.task_alt_rounded,
      color: AppColors.leafDeep,
      value: _percent(weekly.rate),
      label: 'Cumplimiento semanal',
      explanation: weekly.total == 0
          ? 'Aún no hay actividades esta semana.'
          : 'Completaste ${weekly.completed.length} de ${weekly.total} actividades desde el lunes.',
      onOpen: (task) => _open(context, task),
      empty: 'Aún no hay actividades esta semana.',
      sections: [
        for (final entry in weekly.byDay.entries)
          (
            '${_weekdayNames[entry.key.weekday - 1]} ${entry.key.day}',
            [for (final task in entry.value) ActivityEntry.task(task, detail: 'Completada a las ${TimeFormat.clock(task.completedAt!)}')],
          ),
        ('Pendientes', [for (final task in weekly.pending) ActivityEntry.task(task, detail: 'Era para ${_plannedLabel(task, today)}')]),
      ],
    );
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
    return Column(
      children: [
        MainIndicator(
          label: quality.label,
          verdict: quality.total == 0
              ? const TextSpan(text: 'Pronto podré decirte cómo vas.')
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
        ),
        const SizedBox(height: 14),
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
                  off: streak.currentStreak == 0,
                  onTap: openStreak,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SideIndicator(
                  key: const ValueKey('indicator-week'),
                  icon: Icons.calendar_month_rounded,
                  color: AppColors.electricBlue,
                  word: rateWord(month ? monthRate : weekly.rate),
                  detail: month
                      ? (planned.isEmpty ? 'aún sin datos' : '$monthDone de ${planned.length}')
                      : (weekly.total == 0 ? 'aún sin datos' : '${weekly.completed.length} de ${weekly.total}'),
                  label: month ? 'Cumplimiento del mes' : 'Cumplimiento semanal',
                  off: (month ? monthRate : weekly.rate) == null,
                  onTap: openWeek,
                ),
              ),
            ],
          ),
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

/// Resumen de la calidad: el valor en palabras, el porcentaje y por qué.
/// PI1: cómo se calcula, en grande («18 de 22 = 82 %»), el registro y los
/// niveles con su porcentaje (el actual resaltado).
class _QualitySummary extends StatelessWidget {
  const _QualitySummary({required this.quality});

  final PlanningQuality quality;

  static const _levels = [('Muy bien', 85), ('Bien', 70), ('Mejorable', 55), ('Regular', 40), ('No muy bien', 0)];

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final rate = quality.rate;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF0B9A64);
    return Container(
      key: const ValueKey('quality-summary'),
      padding: context.pad(14, 12, 14, 12),
      decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: Superficie.sombra(context)),
      child: Column(
        children: [
          Text('Cómo se calcula', style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
          if (rate != null)
            Text(
              '${quality.onPlan.length} de ${quality.total} = ${(rate * 100).round()} %',
              key: const ValueKey('quality-formula'),
              style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(22)),
            ),
          SizedBox(height: context.px(4)),
          Text(quality.summary, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(10.5))),
          SizedBox(height: context.px(10)),
          for (final (name, from) in _levels)
            Container(
              margin: EdgeInsets.only(bottom: context.px(3)),
              padding: context.pad(10, 5, 10, 5),
              decoration: BoxDecoration(
                color: name == quality.label ? green.withValues(alpha: .14) : Colors.transparent,
                borderRadius: BorderRadius.circular(context.px(9)),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(name, style: AppText.body.copyWith(color: name == quality.label ? green : moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11)))),
                  Text(from == 0 ? 'menos de 40 %' : 'desde $from %', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10))),
                ],
              ),
            ),
        ],
      ),
    );
  }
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

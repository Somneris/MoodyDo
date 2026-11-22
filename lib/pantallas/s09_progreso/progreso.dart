// Qué hace: 9 · Progreso (PR1–PR7): la calidad arriba, la racha y el cumplimiento,
//   «Lo que encontré» y los logros.
// Usado por: pantallas/s00_lenguaje_visual/marco.dart,
//   pantallas/s10_cuenta/cuenta.dart
// Depende de: algorithm/algorithm_topics.dart, algorithm/category_rules.dart,
//   algorithm/insights.dart, algorithm/profile_indicators.dart,
//   models/category.dart, models/task.dart, models/user_profile.dart,
//   pantallas/flujos.dart, pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/insignia.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s02_escribir/campos.dart,
//   pantallas/s08_listas/categoria.dart, pantallas/s08_listas/hoja_lista.dart,
//   pantallas/s09_progreso/indicadores.dart, pantallas/s09_progreso/partes.dart,
//   pantallas/s09_progreso/racha.dart, pantallas/s10_cuenta/categorias.dart,
//   pantallas/s10_cuenta/cuenta.dart, pantallas/s10_cuenta/editores.dart,
//   pantallas/s10_cuenta/rutinas.dart, pantallas/s10_cuenta/sincronizar.dart,
//   services/time_format.dart, state/app_controller.dart,
//   state/session_controller.dart, sync/sync_service.dart, paquete provider
// Notas: Las preferencias se editan desde «Cuenta y ajustes» (sección 10).
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';
import 'package:provider/provider.dart';

import '../../algorithm/algorithm_topics.dart';
import '../../algorithm/category_rules.dart';
import '../../algorithm/insights.dart';
import '../../algorithm/profile_indicators.dart';
import '../../models/category.dart';
import '../../models/task.dart';
import '../../models/user_profile.dart';
import '../../services/time_format.dart';
import '../../state/app_controller.dart';
import '../../state/session_controller.dart';
import '../../sync/sync_service.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s08_listas/hoja_lista.dart';
import '../s00_lenguaje_visual/insignia.dart';
import '../s10_cuenta/categorias.dart';
import '../s10_cuenta/editores.dart';
import 'partes.dart';
import '../s10_cuenta/rutinas.dart';
import '../s10_cuenta/sincronizar.dart';
import '../s02_escribir/campos.dart' show formatDuration;
import '../s00_lenguaje_visual/componentes.dart';
import '../s08_listas/categoria.dart';
import '../flujos.dart';
import 'indicadores.dart';
import '../s10_cuenta/cuenta.dart';
import 'racha.dart';

const _weekdayNames = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
const _weekdayLetters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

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
    final insights = const InsightEngine().forProfile(controller.profile, indicators: indicators);
    final streak = controller.streak;
    final quality = indicators.quality;
    final logros = <(IconData, String)>[
      for (final insight in insights.where((i) => i.good)) (Icons.check_rounded, insight.text),
      if (streak.currentStreak >= 3) (Icons.local_fire_department_rounded, 'Llevas ${streak.currentStreak} días de racha'),
      if ((quality.rate ?? 0) >= .85) (Icons.verified_rounded, 'Cumpliste ${quality.onPlan.length} de ${quality.total} como las planeaste'),
      if ((indicators.weekly.rate ?? 0) >= .7)
        (Icons.task_alt_rounded, 'Esta semana completaste ${indicators.weekly.completed.length} de ${indicators.weekly.total}'),
    ];
    final improve = insights.where((i) => !i.good).toList();
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            key: const ValueKey('profile-scroll'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              PeriodChips(month: _month, onChanged: (month) => setState(() => _month = month)),
              _Indicators(indicators: indicators, month: _month),
              const SizedBox(height: 18),
              if (improve.isNotEmpty) FindingsCarousel(key: const ValueKey('moody-says'), findings: improve),
              if (improve.isEmpty && logros.isEmpty)
                Text(
                  'Cuando tenga registros suficientes, te diré algo cierto sobre ti.',
                  key: const ValueKey('moody-says-text'),
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(color: context.moody.textSecondary),
                ),
              if (logros.isNotEmpty) ...[const SizedBox(height: 14), AchievementsCard(items: logros.take(4).toList(), allGood: improve.isEmpty)],
              const _SectionTitle('Tu rendimiento'),
              _Recommendations(indicators: indicators),
              _Details(indicators: indicators),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
    child: Text(text, style: AppText.sectionTitle.copyWith(color: context.moody.textPrimary, fontSize: context.px(11.8))),
  );
}

/// Tarjeta de una sección del Perfil.
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.icon, required this.child, this.onTap, this.cardKey, this.topic});

  final String title;
  final IconData icon;
  final Widget child;
  final VoidCallback? onTap;
  final Key? cardKey;

  /// Si es del algoritmo, lleva la insignia «Moody».
  final AlgorithmTopic? topic;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MoodyCard(
        key: cardKey,
        depth: 2,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: AppColors.electricBlue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(9.8))),
                ),
                if (topic != null) MoodyBadge(topic: topic!),
                if (onTap != null) Icon(Icons.chevron_right_rounded, size: 18, color: moody.textMuted),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: AppText.caption.copyWith(color: context.moody.textSecondary, fontSize: context.px(8.2)));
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
        decoration: BoxDecoration(color: moody.isDark ? const Color(0xFF10141C) : const Color(0xFFECEFF4), borderRadius: BorderRadius.circular(20)),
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
    final bestDay = indicators.bestDay;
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
    void openStreak() => _page(
      context,
      title: 'Tu racha',
      icon: Icons.local_fire_department_rounded,
      color: AppColors.flame,
      value: '${streak.currentStreak}',
      label: streak.currentStreak == 1 ? 'día de racha' : 'días de racha',
      flame: streak.currentStreak > 0,
      explanation: 'Días seguidos completando al menos una actividad. Tu mejor racha: ${streak.bestStreak} días.',
      onOpen: (task) => _open(context, task),
      empty: 'Completa una actividad para empezar tu racha.',
      sections: [
        if (bestDay != null)
          (
            'Tu mejor día · ${TaskLabels.day(bestDay, today: today)}',
            [for (final task in indicators.bestDayTasks) ActivityEntry.task(task, detail: 'A las ${TimeFormat.clock(task.completedAt!)}')],
          ),
      ],
      trailing: (pageContext) => TextButton.icon(
        key: const ValueKey('open-achievements'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Racha y logros')),
              body: const StreakScreen(),
            ),
          ),
        ),
        icon: const Icon(Icons.emoji_events_rounded, size: 18),
        label: const Text('Racha y logros'),
      ),
    );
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
class _QualitySummary extends StatelessWidget {
  const _QualitySummary({required this.quality});

  final PlanningQuality quality;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      key: const ValueKey('quality-summary'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.electricBlue.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Text(quality.label ?? 'Sin datos', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(14.4))),
          if (quality.rate != null)
            Text('${(quality.rate! * 100).round()} % según lo planificado', style: AppText.caption.copyWith(color: moody.textSecondary)),
          const SizedBox(height: 8),
          Text(
            quality.summary,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: moody.textPrimary, fontSize: context.px(9.2)),
          ),
          const SizedBox(height: 8),
          const MoodyBadge(topic: AlgorithmTopic.quality),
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
  Widget Function(BuildContext context)? trailing,
  bool collapsed = false,
  bool flame = false,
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
      trailing: trailing,
      collapsed: collapsed,
      flame: flame,
      empty: empty,
    ),
  ),
);

/// Las gráficas, plegadas bajo «Ver detalles».
class _Details extends StatefulWidget {
  const _Details({required this.indicators});

  final ProfileIndicators indicators;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: TextButton.icon(
          key: const ValueKey('profile-details'),
          onPressed: () => setState(() => _open = !_open),
          icon: Icon(_open ? Icons.expand_less_rounded : Icons.bar_chart_rounded, size: 18),
          label: Text(_open ? 'Ocultar detalles' : 'Ver detalles'),
        ),
      ),
      AnimatedSize(
        duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _open
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Distribution(indicators: widget.indicators),
                  _Activity(indicators: widget.indicators),
                  _Periods(indicators: widget.indicators),
                ],
              )
            : const SizedBox(width: double.infinity),
      ),
    ],
  );
}

// -----------------------------------------------------------------------------
// Rendimiento
// -----------------------------------------------------------------------------

class _Distribution extends StatelessWidget {
  const _Distribution({required this.indicators});

  final ProfileIndicators indicators;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final today = context.watch<AppController>().now;
    final shares = indicators.shares;
    final hasTime = shares.any((share) => share.minutes > 0);
    return _Card(
      cardKey: const ValueKey('profile-distribution'),
      title: indicators.sharesAreWeekly ? 'Tu tiempo esta semana' : 'Tu tiempo en 30 días',
      icon: Icons.donut_large_rounded,
      child: !hasTime
          ? const _Empty('Al completar actividades verás el tiempo real de cada categoría frente al que quisieras.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 8,
                      decoration: BoxDecoration(color: AppColors.electricBlue, borderRadius: BorderRadius.circular(2)),
                    ),
                    const SizedBox(width: 5),
                    Text('Real', style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.6))),
                    const SizedBox(width: 12),
                    Container(width: 2, height: 12, color: moody.textPrimary),
                    const SizedBox(width: 5),
                    Text('Lo que quisieras', style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.6))),
                  ],
                ),
                const SizedBox(height: 4),
                for (final share in shares)
                  _ShareRow(
                    key: ValueKey('share-row-${share.name}'),
                    share: share,
                    onTap: () => showActivityList(
                      context,
                      title: share.name,
                      explanation: _comparison(share, weekly: indicators.sharesAreWeekly),
                      onOpen: (task) => AppFlows.openTask(context, task),
                      empty: 'No completaste actividades de esta categoría en este periodo.',
                      sections: [
                        (
                          'Completadas',
                          [
                            for (final task in share.tasks)
                              ActivityEntry.task(
                                task,
                                detail:
                                    '${formatDuration(task.actualDurationMinutes ?? task.durationMinutes ?? 0)} · ${shortMoment(task.completedAt!, today: today).toLowerCase()}',
                              ),
                          ],
                        ),
                      ],
                      trailing: (sheetContext) => TextButton(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CategoryDetailScreen(category: share.name)));
                        },
                        child: const Text('Ver la categoría'),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

String _comparison(CategoryShare share, {required bool weekly}) {
  final when = weekly ? 'Esta semana' : 'En 30 días';
  final difference = share.difference;
  final lower = share.name.toLowerCase();
  if (difference == null) return '$when dedicaste a $lower el ${share.realPercent.round()} % de tu tiempo.';
  final points = difference.abs().round();
  if (points < 5) return '$when dedicaste a $lower lo que habías previsto (${share.realPercent.round()} %).';
  return '$when dedicaste un $points % ${difference > 0 ? 'más' : 'menos'} a $lower de lo que habías previsto.';
}

class _ShareRow extends StatelessWidget {
  const _ShareRow({super.key, required this.share, required this.onTap});

  final CategoryShare share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final difference = share.difference;
    final color = TaskLabels.categoryColor(share.name);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(TaskLabels.categoryIcon(share.name), size: 15, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    share.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${share.realPercent.round()} %${share.desiredPercent == null ? '' : ' de ${share.desiredPercent!.round()} %'}',
                  style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9)),
                ),
                if (difference != null && difference.abs() >= 5) ...[
                  const SizedBox(width: 6),
                  Text(
                    '${difference > 0 ? '+' : '−'}${difference.abs().round()}',
                    style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(7.9)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return SizedBox(
                  height: 12,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 8,
                        decoration: BoxDecoration(color: moody.surfaceSunken, borderRadius: BorderRadius.circular(4)),
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: (share.realPercent / 100).clamp(0.0, 1.0)),
                        duration: AppMotion.duration(context, const Duration(milliseconds: 500)),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => Container(
                          height: 8,
                          width: width * value,
                          decoration: BoxDecoration(color: AppColors.electricBlue, borderRadius: BorderRadius.circular(4)),
                        ),
                      ),
                      if (share.desiredPercent != null)
                        Positioned(
                          left: (width * (share.desiredPercent! / 100).clamp(0.0, 1.0) - 1).clamp(0.0, width - 2),
                          child: Container(width: 2, height: 12, color: moody.textPrimary),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity({required this.indicators});

  final ProfileIndicators indicators;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final today = context.watch<AppController>().now;
    void list(String title, String explanation, List<(String, List<ActivityEntry>)> sections) =>
        showActivityList(context, title: title, explanation: explanation, sections: sections, onOpen: (task) => AppFlows.openTask(context, task));
    final counts = [
      (
        'count-completed',
        Icons.check_circle_rounded,
        AppColors.leafDeep,
        indicators.completed.length,
        'Completadas',
        () => list('Completadas', 'Lo que completaste en los últimos 30 días.', [
          ('Completadas', [for (final task in indicators.completed.reversed) ActivityEntry.task(task, detail: shortMoment(task.completedAt!, today: today))]),
        ]),
      ),
      (
        'count-rescheduled',
        Icons.update_rounded,
        AppColors.amber,
        indicators.rescheduled.length,
        'Reprogramadas',
        () => list('Reprogramadas', 'Actividades que cambiaron de horario.', [
          ('Reprogramadas', [for (final task in indicators.rescheduled) ActivityEntry.task(task, detail: _movedDetail(task, today))]),
        ]),
      ),
      (
        'count-deleted',
        Icons.delete_outline_rounded,
        AppColors.red,
        indicators.deleted.length,
        'Eliminadas',
        () => list('Eliminadas', 'Actividades planificadas que eliminaste.', [
          (
            'Eliminadas',
            [
              for (final record in indicators.deleted.reversed)
                ActivityEntry.record(record, detail: 'Eliminada ${shortMoment(record.at, today: today).toLowerCase()}'),
            ],
          ),
        ]),
      ),
    ];
    final max = indicators.byWeekday.values.fold<int>(0, (top, list) => list.length > top ? list.length : top);
    final busiest = indicators.busiestWeekday;
    return _Card(
      title: 'Qué hiciste en 30 días',
      icon: Icons.insights_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (key, icon, color, count, label, onTap) in counts) ...[
                if (key != counts.first.$1) const SizedBox(width: 6),
                Expanded(
                  child: Material(
                    color: moody.surfaceSunken,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      key: ValueKey(key),
                      borderRadius: BorderRadius.circular(14),
                      onTap: onTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(icon, size: 15, color: color),
                                const SizedBox(width: 4),
                                Text('$count', style: AppText.metric.copyWith(color: moody.textPrimary, fontSize: context.px(12.5))),
                              ],
                            ),
                            Text(label, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.6))),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Días de mayor actividad',
            style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (max == 0)
            const _Empty('Se verá cuando completes actividades en distintos días.')
          else
            SizedBox(
              key: const ValueKey('weekday-bars'),
              height: 100,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var day = 1; day <= 7; day++)
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: indicators.byWeekday[day]!.isEmpty
                            ? null
                            : () => list(_weekdayNames[day - 1], 'Lo que completaste los ${_weekdayNames[day - 1].toLowerCase()} de los últimos 30 días.', [
                                (
                                  'Completadas',
                                  [
                                    for (final task in indicators.byWeekday[day]!)
                                      ActivityEntry.task(task, detail: shortMoment(task.completedAt!, today: today)),
                                  ],
                                ),
                              ]),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text('${indicators.byWeekday[day]!.length}', style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.2))),
                            const SizedBox(height: 2),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: indicators.byWeekday[day]!.length / max),
                              duration: AppMotion.duration(context, const Duration(milliseconds: 500)),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, _) => Container(
                                width: 20,
                                height: 4 + 48 * value,
                                decoration: BoxDecoration(
                                  color: day == busiest ? AppColors.electricBlue : AppColors.electricBlue.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _weekdayLetters[day - 1],
                              style: AppText.caption.copyWith(
                                color: day == busiest ? moody.textPrimary : moody.textSecondary,
                                fontWeight: day == busiest ? FontWeight.w800 : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (busiest != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Los ${_weekdayNames[busiest - 1].toLowerCase()} son tu día más activo.',
                key: const ValueKey('busiest-day'),
                style: AppText.caption.copyWith(color: moody.textPrimary),
              ),
            ),
        ],
      ),
    );
  }
}

class _Periods extends StatelessWidget {
  const _Periods({required this.indicators});

  final ProfileIndicators indicators;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final today = context.watch<AppController>().now;
    final declared = indicators.declaredPeriods;
    final real = indicators.realBestPeriod;
    final inside = indicators.insideDeclaredRate;
    return _Card(
      cardKey: const ValueKey('profile-periods'),
      title: 'Cuándo rindes de verdad',
      icon: Icons.schedule_rounded,
      onTap: real == null
          ? null
          : () => showActivityList(
              context,
              title: 'Cuándo terminas tus actividades',
              explanation: 'Según la hora en que las completaste en los últimos 30 días.',
              onOpen: (task) => AppFlows.openTask(context, task),
              sections: [
                for (final period in ProductivePeriod.values)
                  if (indicators.byPeriod[period]?.isNotEmpty ?? false)
                    (
                      '${period.label}${declared.contains(period) ? ' · la elegiste' : ''}',
                      [for (final task in indicators.byPeriod[period]!) ActivityEntry.task(task, detail: shortMoment(task.completedAt!, today: today))],
                    ),
              ],
            ),
      child: real == null
          ? const _Empty('Hacen falta al menos 3 actividades completadas. Cuenta la hora en que las terminas.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PeriodLine(
                  icon: Icons.person_rounded,
                  label: 'Dijiste',
                  value: declared.isEmpty ? 'Sin elegir' : declared.map((p) => p.label.toLowerCase()).join(' y '),
                ),
                const SizedBox(height: 6),
                _PeriodLine(
                  icon: Icons.auto_awesome_rounded,
                  label: 'En realidad',
                  value:
                      '${real.label.toLowerCase()} (${(indicators.byPeriod[real]!.length / indicators.completed.length * 100).round()} % de lo que completas)',
                ),
                if (inside != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    inside >= 0.5
                        ? 'El ${(inside * 100).round()} % de lo que completas cae en tus franjas. Van bien.'
                        : 'Solo el ${(inside * 100).round()} % de lo que completas cae en tus franjas. Quizá te convenga cambiarlas.',
                    key: const ValueKey('periods-summary'),
                    style: AppText.caption.copyWith(color: moody.textPrimary),
                  ),
                ],
              ],
            ),
    );
  }
}

class _PeriodLine extends StatelessWidget {
  const _PeriodLine({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: moody.textSecondary),
        const SizedBox(width: 6),
        SizedBox(
          width: 82,
          child: Text(label, style: AppText.caption.copyWith(color: moody.textSecondary)),
        ),
        Expanded(
          child: Text(
            value,
            style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _Recommendations extends StatefulWidget {
  const _Recommendations({required this.indicators});

  final ProfileIndicators indicators;

  @override
  State<_Recommendations> createState() => _RecommendationsState();
}

class _RecommendationsState extends State<_Recommendations> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final all = const InsightEngine().forProfile(controller.profile, indicators: widget.indicators);
    // La primera ya la dice «Moody dice».
    final insights = all.skip(1).toList();
    if (all.isNotEmpty && insights.isEmpty) return const SizedBox.shrink();
    final shown = _all ? insights : insights.take(3).toList();
    return _Card(
      title: 'Recomendaciones',
      icon: Icons.tips_and_updates_rounded,
      topic: AlgorithmTopic.insights,
      child: all.isEmpty
          ? const _Empty('Aparecerán cuando haya registros suficientes para decirte algo cierto sobre ti.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final insight in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          insight.text,
                          style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(9.2)),
                        ),
                        Text(insight.evidence, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9))),
                      ],
                    ),
                  ),
                if (insights.length > 3)
                  Center(
                    child: TextButton(
                      key: const ValueKey('insights-more'),
                      onPressed: () => setState(() => _all = !_all),
                      child: Text(_all ? 'Ver menos' : 'Ver todas (${insights.length})'),
                    ),
                  ),
              ],
            ),
    );
  }
}

// -----------------------------------------------------------------------------
// Preferencias
// -----------------------------------------------------------------------------

/// Las preferencias que usa el algoritmo, como filas de «Cuenta y ajustes»:
/// (clave, icono, título, resumen, al tocar).
List<(String, IconData, String, String, VoidCallback)> preferenceEntries(BuildContext context) {
  final controller = context.watch<AppController>();
  final profile = controller.profile;
  final categories = profile.categories.isEmpty ? CategoryRules.defaults() : profile.categories;
  final sleep = profile.sleepWindow;
  final active = CategoryRules.active(categories);
  return [
    (
      'pref-categories',
      Icons.sell_rounded,
      'Categorías y prioridades',
      active.map((c) => c.name).join(' · '),
      () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _CategoriesEditor(initial: categories))),
    ),
    (
      'pref-sleep',
      Icons.bedtime_rounded,
      'Sueño',
      sleep == null ? 'Sin indicar' : '${TimeFormat.clockMinutes(sleep.bedMinute)} – ${TimeFormat.clockMinutes(sleep.wakeMinute)}',
      () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _SleepEditor())),
    ),
    (
      'pref-periods',
      Icons.wb_sunny_rounded,
      'Franjas productivas',
      profile.productivePeriods.isEmpty ? 'Sin elegir' : profile.productivePeriods.map((p) => p.label).join(' · '),
      () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _PeriodsEditor())),
    ),
    (
      'pref-routines',
      Icons.repeat_rounded,
      'Rutinas',
      profile.fixedRoutines.isEmpty ? 'Ninguna' : profile.fixedRoutines.map((r) => r.name).join(' · '),
      () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _RoutinesEditor())),
    ),
  ];
}

/// Página de edición de una preferencia, con Guardar abajo si hace falta.
class _EditorPage extends StatelessWidget {
  const _EditorPage({required this.title, required this.why, required this.child, this.onSave, this.savesItself = false});

  final String title;
  final String why;
  final Widget child;

  /// `null` mientras no se pueda guardar.
  final VoidCallback? onSave;

  /// La página guarda cada cambio sola (sin botón Guardar).
  final bool savesItself;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Scaffold(
      backgroundColor: moody.background,
      appBar: AppBar(
        backgroundColor: moody.background,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text(title, style: AppText.sectionTitle.copyWith(color: moody.textPrimary)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    children: [
                      Text(
                        why,
                        textAlign: TextAlign.center,
                        style: AppText.caption.copyWith(color: moody.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      child,
                    ],
                  ),
                ),
                if (!savesItself)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: PrimaryButton(key: const ValueKey('pref-save'), label: 'Guardar', onPressed: onSave),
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

Future<void> _save(BuildContext context, UserProfile updated) async {
  final controller = context.read<AppController>();
  final navigator = Navigator.of(context);
  final result = await controller.savePlanningPreferences(updated);
  if (!context.mounted) return;
  AppFlows.showResult(context, result);
  if (result.ok) navigator.pop();
}

class _CategoriesEditor extends StatefulWidget {
  const _CategoriesEditor({required this.initial});

  final List<CategoryPreference> initial;

  @override
  State<_CategoriesEditor> createState() => _CategoriesEditorState();
}

class _CategoriesEditorState extends State<_CategoriesEditor> {
  late List<CategoryPreference> _draft = widget.initial;

  @override
  Widget build(BuildContext context) {
    final profile = context.read<AppController>().profile;
    return _EditorPage(
      title: 'Categorías',
      why: 'Compararé el tiempo que quieres dedicar a cada una con el que realmente le dedicas.',
      onSave: CategoryRules.validate(_draft) == null ? () => _save(context, profile.copyWith(categories: _draft)) : null,
      child: CategoryShareEditor(
        key: const ValueKey('profile-categories'),
        categories: _draft,
        onChanged: (next) => setState(() => _draft = next),
        onOpen: (name) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CategoryDetailScreen(category: name))),
      ),
    );
  }
}

class _SleepEditor extends StatefulWidget {
  const _SleepEditor();

  @override
  State<_SleepEditor> createState() => _SleepEditorState();
}

class _SleepEditorState extends State<_SleepEditor> {
  late SleepWindow _sleep = context.read<AppController>().profile.sleepWindow ?? sleepAt(bedMinute: 23 * 60, wakeMinute: 7 * 60);

  @override
  Widget build(BuildContext context) {
    final profile = context.read<AppController>().profile;
    final hours = _sleep.midHours;
    return _EditorPage(
      title: 'Descanso',
      why: 'Estimo tu energía con él y planifico solo cuando estás despierto.',
      onSave: hours < 3 || hours > 14
          ? null
          : () async {
              final sleep = _sleep;
              final choice = await askPeriodConflict(context, profile.productivePeriods, sleep);
              if (choice != 'keep' || !context.mounted) return;
              await _save(context, profile.copyWith(sleepWindow: sleep));
            },
      child: SleepTimesEditor(sleep: _sleep, onChanged: (sleep) => setState(() => _sleep = sleep)),
    );
  }
}

class _PeriodsEditor extends StatefulWidget {
  const _PeriodsEditor();

  @override
  State<_PeriodsEditor> createState() => _PeriodsEditorState();
}

class _PeriodsEditorState extends State<_PeriodsEditor> {
  late Set<ProductivePeriod> _draft = {...context.read<AppController>().profile.productivePeriods};

  @override
  Widget build(BuildContext context) {
    final profile = context.read<AppController>().profile;
    return _EditorPage(
      title: 'Momentos de rendimiento',
      why: 'Dejo ahí lo más exigente. Elige hasta ${UserProfile.maxProductivePeriods}.',
      onSave: () async {
        final sleep = profile.sleepWindow;
        if (sleep != null) {
          final choice = await askPeriodConflict(context, _draft, sleep);
          if (choice != 'keep' || !context.mounted) return;
        }
        await _save(context, profile.copyWith(productivePeriods: _draft));
      },
      child: PeriodPicker(selected: _draft, onChanged: (next) => setState(() => _draft = next)),
    );
  }
}

class _RoutinesEditor extends StatelessWidget {
  const _RoutinesEditor();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final profile = controller.profile;
    final ranges = [for (final routine in profile.fixedRoutines) EditableRange.from(routine.timeRange, name: routine.name)];
    return _EditorPage(
      title: 'Rutinas',
      why: 'Actividades fijas: nunca recomendaré nada encima de ellas. También aparecen en el calendario.',
      savesItself: true,
      child: RangeListEditor(
        ranges: ranges,
        withName: true,
        addLabel: 'Añadir rutina',
        emptyLabel: 'Sin rutinas por ahora.',
        onChanged: () async {
          final result = await controller.savePlanningPreferences(
            profile.copyWith(
              fixedRoutines: [
                for (final range in ranges) FixedRoutine(name: range.name.trim().isEmpty ? 'Rutina' : range.name.trim(), timeRange: range.toRange()),
              ],
            ),
          );
          if (context.mounted) AppFlows.showResult(context, result);
        },
      ),
    );
  }
}

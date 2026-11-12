// Qué hace: Espacio de consulta del usuario: estadísticas y recomendaciones
//   aprendidas, lo que configuró, notas, ajustes y cuenta.
// Usado por: screens/shell_screen.dart
// Depende de: algorithm/category_rules.dart, algorithm/insights.dart,
//   algorithm/profile_stats.dart, models/category.dart, models/user_profile.dart,
//   screens/category_detail_screen.dart, screens/flows.dart,
//   screens/notes_screen.dart, screens/onboarding_screen.dart,
//   screens/streak_screen.dart, screens/tutorial_screen.dart,
//   services/time_format.dart, state/app_controller.dart,
//   state/device_preferences.dart, theme/app_theme.dart,
//   widgets/category_share_editor.dart, widgets/demo_seed_section.dart,
//   widgets/profile_charts.dart, widgets/profile_section.dart,
//   widgets/routine_editor.dart, widgets/sleep_editor.dart,
//   widgets/sync_section.dart, widgets/ui_kit.dart, paquete provider
// Notas: Cada sección se edita sola con su lápiz; nada entra en edición por
//   defecto.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/category_rules.dart';
import '../algorithm/insights.dart';
import '../algorithm/profile_stats.dart';
import '../models/category.dart';
import '../models/user_profile.dart';
import '../services/time_format.dart';
import '../state/app_controller.dart';
import '../state/device_preferences.dart';
import '../theme/app_theme.dart';
import '../widgets/category_share_editor.dart';
import '../widgets/demo_seed_section.dart';
import '../widgets/profile_charts.dart';
import '../widgets/profile_section.dart';
import '../widgets/routine_editor.dart';
import '../widgets/sleep_editor.dart';
import '../widgets/sync_section.dart';
import '../widgets/ui_kit.dart';
import 'category_detail_screen.dart';
import 'flows.dart';
import 'notes_screen.dart';
import 'onboarding_screen.dart';
import 'streak_screen.dart';
import 'tutorial_screen.dart';

/// El espacio donde se consulta lo que la app sabe del usuario: lo que aprendió
/// de su comportamiento y lo que configuró, separados y sin formularios a la
/// vista. Cada sección se edita sola con su lápiz.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final stats = ProfileStats.compute(
      tasks: controller.tasks,
      profile: controller.profile,
      logs: controller.dailyLogs,
      now: controller.now,
    );
    return Scaffold(
      backgroundColor: moody.background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            key: const ValueKey('profile-scroll'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              const _AccountHeader(),
              if (controller.canCompletePreferences) const _CompletePreferences(),
              const SourceHeader(
                title: 'Lo que he aprendido',
                source: 'Aprendido',
                color: AppColors.electricBlue,
                icon: Icons.auto_awesome_rounded,
              ),
              _Performance(stats: stats),
              _Categories(stats: stats),
              _DayParts(stats: stats),
              _EnergySatisfaction(stats: stats),
              _Recommendations(stats: stats),
              const SourceHeader(
                title: 'Lo que me contaste',
                source: 'Configurado por ti',
                color: AppColors.leafDeep,
                icon: Icons.person_rounded,
              ),
              const _ConfiguredSections(),
              const _NotesEntry(),
              const _Settings(),
              const SizedBox(height: 10),
              const SyncSection(),
              const SizedBox(height: 10),
              const DemoSeedSection(),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Cuenta
// -----------------------------------------------------------------------------

class _AccountHeader extends StatelessWidget {
  const _AccountHeader();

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
    final moody = context.moody;
    final name = controller.displayName?.trim();
    final hasName = name != null && name.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Column(
        children: [
          InkWell(
            key: const ValueKey('profile-name'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => _rename(context, controller),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      hasName ? name : '¿Cómo quieres que te llame?',
                      textAlign: TextAlign.center,
                      style: AppText.headline.copyWith(
                        color: hasName ? moody.textPrimary : moody.textMuted,
                        fontSize: hasName ? 24 : 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.edit_rounded, size: 15, color: moody.textMuted),
                ],
              ),
            ),
          ),
          if (controller.isGuest)
            Wrap(
              alignment: WrapAlignment.center,
              children: [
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
              ],
            )
          else
            TextButton(
              key: const ValueKey('profile-sign-out'),
              onPressed: () => SyncSection.confirmSignOut(context),
              child: Text('Cerrar sesión', style: TextStyle(color: moody.textSecondary)),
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
    content: TextField(
      key: const ValueKey('name-field'),
      controller: _field,
      textCapitalization: TextCapitalization.words,
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(
        key: const ValueKey('name-save'),
        onPressed: () => Navigator.pop(context, _field.text),
        child: const Text('Guardar'),
      ),
    ],
  );
}

class _CompletePreferences extends StatelessWidget {
  const _CompletePreferences();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: MoodyCard(
      key: const ValueKey('complete-preferences'),
      color: AppColors.electricBlue.withValues(alpha: 0.08),
      depth: 0,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const OnboardingScreen(editing: true)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.tune_rounded, size: 18, color: AppColors.electricBlue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Cuéntame tus categorías, tu descanso y cuándo rindes más.',
              style: AppText.caption.copyWith(color: context.moody.textPrimary),
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 18, color: context.moody.textMuted),
        ],
      ),
    ),
  );
}

// -----------------------------------------------------------------------------
// Lo aprendido
// -----------------------------------------------------------------------------

/// Decimal con coma, como se escribe en español.
String _decimal(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

String _hours(double minutes) {
  if (minutes < 60) return '${minutes.round()} min';
  final hours = minutes / 60;
  return hours >= 10 || hours % 1 == 0 ? '${hours.toStringAsFixed(0)} h' : '${_decimal(hours)} h';
}

class _Performance extends StatelessWidget {
  const _Performance({required this.stats});

  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final rate = stats.completionRate;
    final average = stats.averageMinutes;
    return ProfileCard(
      title: 'Tu rendimiento',
      icon: Icons.bar_chart_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatGrid(
            tiles: [
              StatTile(
                key: const ValueKey('profile-streak'),
                value: '${controller.streak.currentStreak}',
                label: 'días de racha',
                icon: Icons.local_fire_department_rounded,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Racha y logros')),
                      body: const StreakScreen(),
                    ),
                  ),
                ),
              ),
              StatTile(key: const ValueKey('stat-completed'), value: '${stats.completed}', label: 'completadas'),
              StatTile(key: const ValueKey('stat-rate'), value: rate == null ? '—' : '${(rate * 100).round()} %', label: 'cumplimiento'),
              StatTile(key: const ValueKey('stat-time'), value: stats.totalMinutes == 0 ? '—' : _hours(stats.totalMinutes), label: 'tiempo dedicado'),
              StatTile(key: const ValueKey('stat-average'), value: average == null ? '—' : _hours(average), label: 'promedio por tarea'),
              StatTile(
                key: const ValueKey('stat-best'),
                value: stats.bestPeriodRate == null ? '—' : '${(stats.bestPeriodRate! * 100).round()} %',
                label: stats.bestPeriod == null ? 'mejor franja' : 'mejor franja: ${ProfileStats.periodLabel(stats.bestPeriod).toLowerCase()}',
              ),
            ],
          ),
          const ChartTitle('Evolución del cumplimiento', detail: 'Últimas cuatro semanas, por su lunes'),
          if (stats.hasEvolution)
            ColumnChart(
              key: const ValueKey('chart-evolution'),
              columns: [
                for (final week in stats.weeks)
                  (
                    '${week.start.day}/${week.start.month}',
                    week.rate,
                    week.rate == null ? '—' : '${(week.rate! * 100).round()} %',
                  ),
              ],
            )
          else
            const EmptyHint(
              'Se verá cuando tengas resultados en al menos dos semanas. Se cuentan las actividades completadas y las que marques como no realizadas.',
            ),
        ],
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({required this.stats});

  final ProfileStats stats;

  void _open(BuildContext context, String name) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => CategoryDetailScreen(category: name)),
  );

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final underserved = stats.underserved;
    return ProfileCard(
      title: 'Tu tiempo por categoría',
      icon: Icons.donut_large_rounded,
      child: stats.hasShares
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ChartLegend(
                  items: [
                    (const Size(14, 8), AppColors.electricBlue, 'Real'),
                    (const Size(2, 12), moody.textPrimary, 'Lo que quisieras'),
                  ],
                ),
                for (final share in stats.shares)
                  TargetBar(
                    key: ValueKey('share-row-${share.name}'),
                    label: share.name,
                    real: share.realPercent,
                    ideal: share.desiredPercent,
                    detail:
                        '${_hours(share.minutes)} · ${share.realPercent.round()} %${share.desiredPercent == null ? '' : ' de ${share.desiredPercent!.round()} %'}',
                    onTap: () => _open(context, share.name),
                  ),
                if (underserved.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Reciben menos de lo que quisieras: ${underserved.map((share) => share.name).join(', ')}.',
                      key: const ValueKey('underserved'),
                      style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12.5),
                    ),
                  ),
              ],
            )
          : const EmptyHint(
              'Al completar actividades verás aquí a qué dedicas tu tiempo frente a lo que quisieras.',
            ),
    );
  }
}

class _DayParts extends StatelessWidget {
  const _DayParts({required this.stats});

  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final weekTotal = stats.parts.fold<int>(0, (sum, part) => sum + part.week);
    final monthTotal = stats.parts.fold<int>(0, (sum, part) => sum + part.month);
    final week = stats.busiestPartWeek;
    final month = stats.busiestPartMonth;
    return ProfileCard(
      title: 'Tus jornadas',
      icon: Icons.wb_twilight_rounded,
      child: stats.hasParts
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ChartLegend(
                  items: [
                    (const Size(14, 8), AppColors.electricBlue, 'Últimos 7 días'),
                    (const Size(14, 8), moody.textMuted, 'Últimos 30 días'),
                  ],
                ),
                CompareBars(
                  key: const ValueKey('chart-parts'),
                  rows: [
                    for (final part in stats.parts)
                      (
                        part.part.label,
                        weekTotal == 0 ? 0.0 : part.week / weekTotal,
                        weekTotal == 0 ? '0 %' : '${(part.week / weekTotal * 100).round()} %',
                        monthTotal == 0 ? 0.0 : part.month / monthTotal,
                        monthTotal == 0 ? '0 %' : '${(part.month / monthTotal * 100).round()} %',
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  week != null && week == month
                      ? 'Tu jornada más activa es la ${week.label.toLowerCase()}, tanto en 7 como en 30 días.'
                      : [
                          if (week != null) 'En los últimos 7 días tu jornada más activa es la ${week.label.toLowerCase()}.',
                          if (month != null) 'En 30 días, la ${month.label.toLowerCase()}.',
                        ].join(' '),
                  key: const ValueKey('parts-summary'),
                  style: AppText.caption.copyWith(color: moody.textPrimary),
                ),
                for (final entry in stats.partByCategory.entries)
                  Text(
                    '${entry.key}: sobre todo en la ${entry.value.label.toLowerCase()}.',
                    style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
                  ),
              ],
            )
          : const EmptyHint(
              'Hacen falta al menos 3 actividades completadas. Se cuenta la hora en que las terminas, no la que tenían planificada.',
            ),
    );
  }
}

class _EnergySatisfaction extends StatelessWidget {
  const _EnergySatisfaction({required this.stats});

  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final bands = stats.energyBands;
    final maxPerDay = bands.fold<double>(0, (max, band) => band.averagePerDay > max ? band.averagePerDay : max);
    return ProfileCard(
      title: 'Energía y satisfacción',
      icon: Icons.bolt_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Energía que reportaste, de 0 a 100', style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12)),
          const SizedBox(height: 6),
          if (stats.hasEnergy)
            TrendLine(
              key: const ValueKey('chart-energy'),
              points: [
                for (final log in stats.energyPoints) (log.dateKey.substring(5), log.energy!.toDouble()),
              ],
            )
          else
            const EmptyHint('Se verá con 3 días de registro de energía. Lo registras cada mañana o tocando el indicador de energía.'),
          const ChartTitle('Actividades completadas según tu energía', detail: 'Promedio por día'),
          if (stats.hasEnergyBands && maxPerDay > 0)
            ColumnChart(
              key: const ValueKey('chart-energy-bands'),
              height: 56,
              columns: [
                for (final band in bands)
                  (band.label, band.days == 0 ? null : band.averagePerDay / maxPerDay, band.days == 0 ? '—' : _decimal(band.averagePerDay)),
              ],
            )
          else
            const EmptyHint('Hacen falta días con distintos niveles de energía para poder compararlos.'),
          const ChartTitle('Satisfacción al terminar'),
          if (stats.hasSatisfaction)
            Text(
              '${_decimal(stats.averageSatisfaction!)} de 5 en ${stats.satisfactionSamples} actividades'
              '${stats.averageExpected == null ? '' : ' (esperabas ${_decimal(stats.averageExpected!)})'}.',
              key: const ValueKey('satisfaction-summary'),
              style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 14),
            )
          else
            const EmptyHint('Al completar una actividad puedes contar si te gustó hacerla. Con 3 respuestas aparecerá aquí.'),
          const SizedBox(height: 8),
          ExpansionTile(
            key: const ValueKey('how-it-works'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 6),
            dense: true,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text('Cómo se calcula esto', style: AppText.caption.copyWith(color: moody.textSecondary)),
            children: [
              Text(
                'Tu energía es una estimación para planificar, no una medición médica. Parte de tu reporte del día o, si no hay, de tus horarios de sueño. '
                'Baja con el tiempo y con lo que haces, sube con tus descansos y cambia con lo que respondes tras cada tarea. Lo que tú digas siempre manda.',
                key: const ValueKey('energy-explanation'),
                style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Text(
                'Solo guardo datos agregados de tu comportamiento, por categoría: tiempos, cumplimiento, reprogramaciones y respuestas. '
                'Los registros individuales se borran a los 30 días; esta memoria se conserva.',
                key: const ValueKey('memory-explanation'),
                style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Recommendations extends StatefulWidget {
  const _Recommendations({required this.stats});

  final ProfileStats stats;

  @override
  State<_Recommendations> createState() => _RecommendationsState();
}

class _RecommendationsState extends State<_Recommendations> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final insights = const InsightEngine().forProfile(controller.profile, stats: widget.stats);
    final shown = _all ? insights : insights.take(3).toList();
    return ProfileCard(
      title: 'Recomendaciones',
      icon: Icons.tips_and_updates_rounded,
      child: insights.isEmpty
          ? const EmptyHint('Aparecerán cuando haya registros suficientes para decirte algo cierto sobre ti.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final insight in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(insight.text, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: 14)),
                        Text(insight.evidence, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12)),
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
// Lo configurado
// -----------------------------------------------------------------------------

class _ConfiguredSections extends StatelessWidget {
  const _ConfiguredSections();

  static const _note = 'Las próximas recomendaciones pueden cambiar; tu historial se conserva.';

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final profile = controller.profile;

    Future<bool> save(UserProfile updated) async {
      final result = await controller.savePlanningPreferences(updated);
      if (context.mounted) AppFlows.showResult(context, result);
      return result.ok;
    }

    Widget line(String text) => Text(text, style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 14));
    Widget hint(String text) => Text(text, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12));

    final categories = profile.categories.isEmpty ? CategoryRules.defaults() : profile.categories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditableSection<List<CategoryPreference>>(
          id: 'categories',
          title: 'Tus categorías',
          icon: Icons.sell_rounded,
          note: _note,
          begin: () => categories,
          canSave: (draft) => CategoryRules.validate(draft) == null,
          onSave: (draft) => save(profile.copyWith(categories: draft)),
          viewBuilder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final category in categories.where((category) => !category.archived))
                InkWell(
                  key: ValueKey('category-open-${category.name}'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => CategoryDetailScreen(category: category.name)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: TaskLabels.categoryColor(category.name), shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: line(category.name)),
                        Text('${category.sharePercent} %', style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 13)),
                        Icon(Icons.chevron_right_rounded, size: 16, color: moody.textMuted),
                      ],
                    ),
                  ),
                ),
              for (final archived in categories.where((category) => category.archived))
                InkWell(
                  key: ValueKey('archived-${archived.name}'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => CategoryDetailScreen(category: archived.name)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text('${archived.name} · archivada', style: AppText.caption.copyWith(color: moody.textMuted)),
                  ),
                ),
            ],
          ),
          editBuilder: (context, draft, change) => CategoryShareEditor(
            key: const ValueKey('profile-categories'),
            categories: draft,
            onChanged: change,
          ),
        ),
        EditableSection<Set<ProductivePeriod>>(
          id: 'productive',
          title: 'Cuándo rindes más',
          icon: Icons.insights_rounded,
          note: _note,
          begin: () => {...profile.productivePeriods},
          onSave: (draft) => save(profile.copyWith(productivePeriods: draft)),
          viewBuilder: (context) => profile.productivePeriods.isEmpty
              ? const EmptyHint('Aún no has elegido. Favorecen tus tareas más exigentes.')
              : line(profile.productivePeriods.map((period) => period.label).join(' · ')),
          editBuilder: (context, draft, change) => Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final period in ProductivePeriod.values)
                FilterChip(
                  key: ValueKey('productive-${period.name}'),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  label: Text(period.label),
                  selected: draft.contains(period),
                  onSelected: (selected) {
                    if (selected && draft.length >= UserProfile.maxProductivePeriods) return;
                    change(selected ? {...draft, period} : ({...draft}..remove(period)));
                  },
                ),
            ],
          ),
        ),
        EditableSection<SleepWindow>(
          id: 'sleep',
          title: 'Tu descanso',
          icon: Icons.bedtime_rounded,
          note: 'Es solo un punto de partida para estimar tu energía; tus reportes lo corrigen.',
          begin: () => profile.sleepWindow ?? SleepEditor.defaultWindow,
          onSave: (draft) => save(profile.copyWith(sleepWindow: draft)),
          viewBuilder: (context) {
            final sleep = profile.sleepWindow;
            return sleep == null
                ? const EmptyHint('Aún no lo has indicado.')
                : line(
                    'Te acuestas entre ${TimeFormat.clockMinutes(sleep.bedtimeEarliest)} y ${TimeFormat.clockMinutes(sleep.bedtimeLatest)}, '
                    'y te levantas entre ${TimeFormat.clockMinutes(sleep.wakeEarliest)} y ${TimeFormat.clockMinutes(sleep.wakeLatest)}.',
                  );
          },
          editBuilder: (context, draft, change) => SleepEditor(value: draft, onChanged: change),
        ),
        ProfileCard(
          title: 'Disponibilidad habitual',
          icon: Icons.event_available_rounded,
          child: _RangeSection(
            ranges: () => profile.usualAvailability.map(EditableRange.from).toList(),
            addLabel: 'Añadir horario',
            emptyLabel: 'Sin disponibilidad no puedo recomendarte horarios.',
            onSave: (ranges) => save(profile.copyWith(usualAvailability: ranges.map((r) => r.toRange()).toList())),
          ),
        ),
        ProfileCard(
          title: 'Rutinas',
          icon: Icons.repeat_rounded,
          child: _RangeSection(
            withName: true,
            ranges: () => [
              for (final routine in profile.fixedRoutines) EditableRange.from(routine.timeRange, name: routine.name),
            ],
            addLabel: 'Añadir rutina',
            emptyLabel: 'Sin rutinas. Nunca se recomienda nada dentro de ellas.',
            onSave: (ranges) => save(profile.copyWith(
              fixedRoutines: [
                for (final range in ranges)
                  FixedRoutine(name: range.name.trim().isEmpty ? 'Rutina' : range.name.trim(), timeRange: range.toRange()),
              ],
            )),
          ),
        ),
        EditableSection<(int, int)>(
          id: 'times',
          title: 'Tiempos de planificación',
          icon: Icons.timelapse_rounded,
          begin: () => (profile.defaultMarginMinutes, profile.graceMinutes),
          onSave: (draft) => save(profile.copyWith(defaultMarginMinutes: draft.$1, graceMinutes: draft.$2)),
          viewBuilder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              line('Tiempo entre actividades: ${profile.defaultMarginMinutes} min'),
              hint('Se deja libre entre una actividad y otra. Mientras haya pocos datos usa este valor; luego lo ajusta tu historial de cada categoría.'),
              const SizedBox(height: 6),
              line('Espera antes de preguntar por una vencida: ${profile.graceMinutes ~/ 60} h'),
              hint('Cuánto espero tras pasar la hora de una actividad antes de preguntarte qué pasó con ella.'),
            ],
          ),
          editBuilder: (context, draft, change) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              hint('Tiempo entre actividades'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final minutes in const [0, 5, 10, 15, 30])
                    ChoiceChip(
                      key: ValueKey('margin-$minutes'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      label: Text('$minutes min'),
                      selected: draft.$1 == minutes,
                      onSelected: (_) => change((minutes, draft.$2)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              hint('Espera antes de preguntar por una vencida'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final minutes in const [60, 120])
                    ChoiceChip(
                      key: ValueKey('grace-$minutes'),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      label: Text('${minutes ~/ 60} h'),
                      selected: draft.$2 == minutes,
                      onSelected: (_) => change((draft.$1, minutes)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Rutinas o disponibilidad: cada tarjeta se edita en su panel y se guarda al
/// confirmar, igual que una tarea.
class _RangeSection extends StatelessWidget {
  const _RangeSection({
    required this.ranges,
    required this.addLabel,
    required this.emptyLabel,
    required this.onSave,
    this.withName = false,
  });

  final List<EditableRange> Function() ranges;
  final String addLabel;
  final String emptyLabel;
  final Future<bool> Function(List<EditableRange>) onSave;
  final bool withName;

  @override
  Widget build(BuildContext context) {
    final current = ranges();
    return RangeListEditor(
      ranges: current,
      withName: withName,
      addLabel: addLabel,
      emptyLabel: emptyLabel,
      onChanged: () => onSave(current),
    );
  }
}

class _NotesEntry extends StatelessWidget {
  const _NotesEntry();

  @override
  Widget build(BuildContext context) {
    final count = context.watch<AppController>().notes.length;
    final moody = context.moody;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MoodyCard(
        key: const ValueKey('open-notes'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const NotesScreen()),
        ),
        child: Row(
          children: [
            const Icon(Icons.sticky_note_2_rounded, size: 18, color: AppColors.electricBlue),
            const SizedBox(width: 8),
            Expanded(child: Text('Mis notas', style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15))),
            Text('$count', style: AppText.pill.copyWith(color: moody.textSecondary)),
            Icon(Icons.chevron_right_rounded, size: 18, color: moody.textMuted),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Ajustes
// -----------------------------------------------------------------------------

class _Settings extends StatelessWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<DevicePreferences>();
    final controller = context.read<AppController>();
    final moody = context.moody;
    Widget label(String text) => Text(text, style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 14));
    return MoodyCard(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      depth: 2,
      child: ExpansionTile(
        key: const ValueKey('settings-toggle'),
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.only(bottom: 10),
        leading: Icon(Icons.settings_rounded, size: 18, color: moody.textSecondary),
        title: Text('Ajustes', style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 15)),
        children: [
          Row(
            children: [
              Expanded(child: label('Tema')),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Claro')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Oscuro')),
                ],
                selected: {prefs.themeMode},
                onSelectionChanged: (value) => prefs.setThemeMode(value.first),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: label('Formato de hora')),
              SegmentedButton<bool>(
                key: const ValueKey('time-format'),
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: true, label: Text('24 h')),
                  ButtonSegment(value: false, label: Text('12 h')),
                ],
                selected: {prefs.use24Hours},
                onSelectionChanged: (value) async {
                  await prefs.setUse24Hours(value.first);
                  await controller.notifications?.refreshTexts(controller.tasks);
                },
              ),
            ],
          ),
          SwitchListTile(
            key: const ValueKey('sounds-switch'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: label('Sonidos'),
            value: prefs.soundsEnabled,
            onChanged: prefs.setSoundsEnabled,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: label('Vibración'),
            value: prefs.hapticsEnabled,
            onChanged: prefs.setHapticsEnabled,
          ),
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                key: const ValueKey('repeat-tutorial'),
                onPressed: () => showTutorial(context),
                icon: const Icon(Icons.school_rounded, size: 18),
                label: const Text('Ver el tutorial'),
              ),
              TextButton.icon(
                key: const ValueKey('repeat-questionnaire'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const OnboardingScreen(editing: true)),
                ),
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Repetir configuración'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

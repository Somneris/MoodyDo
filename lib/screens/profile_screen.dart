// Qué hace: Reúne la información personal y lo aprendido: racha, recomendaciones,
//   categorías, descanso, energía, disponibilidad y preferencias.
// Usado por: screens/shell_screen.dart
// Depende de: algorithm/category_rules.dart, algorithm/insights.dart,
//   models/category.dart, models/daily_log.dart, models/user_profile.dart,
//   screens/category_detail_screen.dart, screens/flows.dart,
//   screens/onboarding_screen.dart, screens/streak_screen.dart,
//   services/haptics.dart, state/app_controller.dart,
//   state/device_preferences.dart, theme/app_theme.dart,
//   widgets/availability_setup_sheet.dart, widgets/category_share_editor.dart,
//   widgets/demo_seed_section.dart, widgets/sync_section.dart, widgets/ui_kit.dart,
//   paquete provider
// Notas: Los cambios se guardan juntos con "Guardar cambios"; el historial no se
//   borra.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/category_rules.dart';
import '../algorithm/insights.dart';
import '../models/category.dart';
import '../models/daily_log.dart';
import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../services/time_format.dart';
import '../state/app_controller.dart';
import '../state/device_preferences.dart';
import '../theme/app_theme.dart';
import '../widgets/availability_setup_sheet.dart';
import '../widgets/category_share_editor.dart';
import '../widgets/demo_seed_section.dart';
import '../widgets/sync_section.dart';
import '../widgets/ui_kit.dart';
import 'category_detail_screen.dart';
import 'flows.dart';
import 'onboarding_screen.dart';
import 'streak_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late UserProfile _base;
  late List<EditableRange> _availability;
  late List<EditableRange> _routines;
  late List<CategoryPreference> _categories;
  late Set<ProductivePeriod> _productive;
  late int _grace;
  late int _margin;
  SleepWindow? _sleep;
  late TaskDistributionPreferences _distribution;
  late final TextEditingController _name;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final controller = context.read<AppController>();
    _name = TextEditingController(text: controller.displayName ?? '');
    _reset(controller.profile);
  }

  void _reset(UserProfile profile) {
    _base = profile;
    _availability = profile.usualAvailability.map(EditableRange.from).toList();
    _routines = profile.fixedRoutines
        .map((routine) => EditableRange.from(routine.timeRange, name: routine.name))
        .toList();
    _categories = profile.categories.isEmpty ? CategoryRules.defaults() : profile.categories;
    _productive = {...profile.productivePeriods};
    _grace = profile.graceMinutes;
    _margin = profile.defaultMarginMinutes;
    _sleep = profile.sleepWindow;
    _distribution = profile.taskDistributionPreferences;
    _dirty = false;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _changed() => setState(() => _dirty = true);

  List<EditableRange> get _all => [..._availability, ..._routines];

  bool get _valid => _all.every((range) => range.error == null);

  Future<void> _save() async {
    if (!_valid || _saving) return;
    setState(() => _saving = true);
    final controller = context.read<AppController>();
    final profile = _base.copyWith(
      usualAvailability: _availability.map((r) => r.toRange()).toList(),
      fixedRoutines: _routines
          .map((r) => FixedRoutine(
                name: r.name.trim().isEmpty ? 'Rutina' : r.name.trim(),
                timeRange: r.toRange(),
              ))
          .toList(),
      categories: _categories,
      productivePeriods: _productive,
      sleepWindow: _sleep,
      graceMinutes: _grace,
      defaultMarginMinutes: _margin,
      taskDistributionPreferences: _distribution,
    );
    final result = await controller.savePlanningPreferences(profile);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (result.ok) _reset(profile);
    });
    if (result.ok) Haptics.light();
    AppFlows.showResult(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final prefs = context.watch<DevicePreferences>();
    final moody = context.moody;
    final insights = const InsightEngine().forProfile(controller.profile);

    Widget section(String title, String? subtitle, List<Widget> children, {IconData? icon}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: MoodyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: AppColors.cyan, size: 22),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(title, style: AppText.cardTitle.copyWith(color: moody.textPrimary)),
                    ),
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle, style: AppText.caption.copyWith(color: moody.textSecondary)),
                ],
                const SizedBox(height: 12),
                ...children,
              ],
            ),
          ),
        );

    Widget toggle(String label, bool? value, ValueChanged<bool?> onChanged) => Row(
      children: [
        Expanded(child: Text(label, style: AppText.body.copyWith(color: moody.textPrimary))),
        SegmentedButton<int>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [
            ButtonSegment(value: 0, label: Text('Sí')),
            ButtonSegment(value: 1, label: Text('No')),
            ButtonSegment(value: 2, label: Text('—')),
          ],
          selected: {value == null ? 2 : (value ? 0 : 1)},
          onSelectionChanged: (s) => onChanged(switch (s.first) { 0 => true, 1 => false, _ => null }),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: moody.background,
      bottomNavigationBar: AnimatedSize(
        duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
        child: _dirty
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.spaceBetween,
                    overflowAlignment: OverflowBarAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => setState(() => _reset(controller.profile)),
                        child: const Text('Descartar'),
                      ),
                      FilledButton.icon(
                        onPressed: _valid && !_saving ? _save : null,
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Guardar cambios'),
                      ),
                    ],
                  ),
                ),
              )
            : const SizedBox.shrink(),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            key: const ValueKey('profile-scroll'),
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              section('Tú', controller.isGuest
                  ? 'Se guarda solo en este dispositivo.'
                  : 'Se sincroniza con tu cuenta.', [
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nombre (opcional)'),
                  onSubmitted: controller.setDisplayName,
                  onTapOutside: (_) {
                    FocusScope.of(context).unfocus();
                    controller.setDisplayName(_name.text);
                  },
                ),
              ], icon: Icons.person_rounded),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: MoodyCard(
                  key: const ValueKey('profile-streak'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const Text('Racha y logros')),
                        body: const StreakScreen(),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.local_fire_department_rounded, color: AppColors.flame),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Racha y logros',
                          style: AppText.cardTitle.copyWith(color: moody.textPrimary),
                        ),
                      ),
                      Text(
                        '${controller.streak.currentStreak}',
                        style: AppText.pill.copyWith(color: moody.textSecondary),
                      ),
                      Icon(Icons.chevron_right_rounded, color: moody.textMuted),
                    ],
                  ),
                ),
              ),
              if (insights.isNotEmpty)
                section('Recomendaciones', 'Salen de tus propios registros.', [
                  for (final insight in insights)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(insight.text, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700)),
                          Text(insight.evidence, style: AppText.caption.copyWith(color: moody.textSecondary)),
                        ],
                      ),
                    ),
                ], icon: Icons.tips_and_updates_rounded),
              section('Tus categorías', 'Cómo quieres repartir tu tiempo. Cambiarlo afecta las próximas recomendaciones; tu historial se conserva.', [
                CategoryShareEditor(
                  key: const ValueKey('profile-categories'),
                  categories: _categories,
                  onChanged: (next) {
                    _categories = next;
                    _changed();
                  },
                  onOpen: (name) => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => CategoryDetailScreen(category: name)),
                  ),
                ),
                for (final archived in _categories.where((category) => category.archived))
                  ListTile(
                    key: ValueKey('archived-${archived.name}'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(archived.name, style: AppText.caption.copyWith(color: moody.textSecondary)),
                    subtitle: const Text('Archivada · su historial se conserva'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => CategoryDetailScreen(category: archived.name)),
                    ),
                  ),
              ], icon: Icons.donut_large_rounded),
              section('Cuándo rindes más', 'Hasta ${UserProfile.maxProductivePeriods} franjas. Favorecen las tareas exigentes.', [
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final period in ProductivePeriod.values)
                      FilterChip(
                        key: ValueKey('productive-${period.name}'),
                        showCheckmark: false,
                        label: Text(period.label),
                        selected: _productive.contains(period),
                        onSelected: (selected) {
                          if (selected && _productive.length >= UserProfile.maxProductivePeriods) return;
                          selected ? _productive.add(period) : _productive.remove(period);
                          _changed();
                        },
                      ),
                  ],
                ),
              ], icon: Icons.insights_rounded),
              section('Márgenes', 'Tu historial los ajusta por categoría cuando hay suficientes datos.', [
                Text('Entre actividades, mientras no hay historial', style: AppText.caption.copyWith(color: moody.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final minutes in const [0, 5, 10, 15, 30])
                      ChoiceChip(
                        key: ValueKey('margin-$minutes'),
                        showCheckmark: false,
                        label: Text('$minutes min'),
                        selected: _margin == minutes,
                        onSelected: (_) {
                          _margin = minutes;
                          _changed();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('Cortesía antes de preguntar por una actividad vencida', style: AppText.caption.copyWith(color: moody.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final minutes in const [60, 120])
                      ChoiceChip(
                        key: ValueKey('grace-$minutes'),
                        showCheckmark: false,
                        label: Text('${minutes ~/ 60} h'),
                        selected: _grace == minutes,
                        onSelected: (_) {
                          _grace = minutes;
                          _changed();
                        },
                      ),
                  ],
                ),
              ], icon: Icons.timelapse_rounded),
              section('Tu descanso', 'Punto de partida para estimar tu energía; tus reportes lo corrigen.', [
                Text(
                  _sleep == null
                      ? 'Aún no lo has indicado. Repite el cuestionario para añadirlo.'
                      : 'Te acuestas entre ${_clock(_sleep!.bedtimeEarliest)} y ${_clock(_sleep!.bedtimeLatest)}, '
                            'y te levantas entre ${_clock(_sleep!.wakeEarliest)} y ${_clock(_sleep!.wakeLatest)}.',
                  style: AppText.body.copyWith(color: moody.textPrimary),
                ),
              ], icon: Icons.bedtime_rounded),
              section('Tu energía', 'Es una estimación para planificar, no una medición médica.', [
                _EnergyHistory(logs: controller.dailyLogs),
                const SizedBox(height: 8),
                Text(
                  'Parte de tu reporte del día o, si no hay, de tus horarios de sueño. Baja con el paso del tiempo y según la '
                  'dificultad y duración de lo que haces. Sube con tus descansos y cambia con lo que respondes tras cada tarea. '
                  'Si lo que dices contradice la estimación, manda lo que dices.',
                  key: const ValueKey('energy-explanation'),
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
              ], icon: Icons.bolt_rounded),
              section('Qué recuerda MoodyDo', 'Solo datos agregados de tu comportamiento, por categoría.', [
                Text(
                  'Tiempos estimados y reales, cumplimiento, puntualidad, reprogramaciones, tareas sin realizar, satisfacción esperada, '
                  'respuestas de energía, franjas de cumplimiento, recomendaciones aceptadas y descansos. Con esto ajusta márgenes y '
                  'horarios. Los registros individuales se borran a los 30 días; esta memoria se conserva.',
                  key: const ValueKey('memory-explanation'),
                  style: AppText.caption.copyWith(color: moody.textSecondary),
                ),
              ], icon: Icons.memory_rounded),
              section('Apariencia y respuesta táctil', null, [
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, label: Text('Sistema'), icon: Icon(Icons.brightness_auto_rounded)),
                    ButtonSegment(value: ThemeMode.light, label: Text('Claro'), icon: Icon(Icons.wb_sunny_rounded)),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Oscuro'), icon: Icon(Icons.nightlight_round)),
                  ],
                  selected: {prefs.themeMode},
                  onSelectionChanged: (value) => prefs.setThemeMode(value.first),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Vibración sutil', style: AppText.body.copyWith(color: moody.textPrimary)),
                  subtitle: Text(
                    'Al completar, elegir un horario o confirmar cambios (Android e iOS).',
                    style: AppText.caption.copyWith(color: moody.textSecondary),
                  ),
                  value: prefs.hapticsEnabled,
                  onChanged: prefs.setHapticsEnabled,
                ),
                Row(
                  children: [
                    Expanded(child: Text('Formato de hora', style: AppText.body.copyWith(color: moody.textPrimary))),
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
                  title: Text('Sonidos', style: AppText.body.copyWith(color: moody.textPrimary)),
                  value: prefs.soundsEnabled,
                  onChanged: prefs.setSoundsEnabled,
                ),
              ], icon: Icons.palette_rounded),
              const SyncSection(),
              const SizedBox(height: 14),
              const DemoSeedSection(),
              section('Perfil heurístico', 'Tus respuestas del cuestionario inicial. Alimentan disponibilidad, energía y distribución; cambiarlas no borra tu historial.', [
                if (controller.profile.questionnaire.isEmpty)
                  Text('Aún no has respondido el cuestionario.', style: AppText.body.copyWith(color: moody.textMuted))
                else
                  for (final entry in _questionLabels.entries)
                    if (controller.profile.questionnaire[entry.key] != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 118,
                              child: Text(entry.value, style: AppText.caption.copyWith(color: moody.textSecondary)),
                            ),
                            Expanded(
                              child: Text(
                                controller.profile.questionnaire[entry.key]!,
                                style: AppText.body.copyWith(color: moody.textPrimary, fontSize: 13.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    key: const ValueKey('repeat-questionnaire'),
                    onPressed: _dirty
                        ? null
                        : () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(builder: (_) => const OnboardingScreen(editing: true)),
                            );
                            if (mounted) setState(() => _reset(context.read<AppController>().profile));
                          },
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('Repetir cuestionario'),
                  ),
                ),
                if (controller.profile.history.processedFeedbackIds.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Aprendizaje: ${controller.profile.history.processedFeedbackIds.length} registros de feedback procesados.',
                      style: AppText.caption.copyWith(color: moody.textSecondary),
                    ),
                  ),
              ], icon: Icons.psychology_alt_rounded),
              section('Disponibilidad habitual', 'Días y horas en las que puedes hacer tareas. Las recomendaciones solo usan estos espacios.', [
                RangeListEditor(ranges: _availability, onChanged: _changed, emptyLabel: 'Sin disponibilidad: no se pueden recomendar horarios.'),
              ], icon: Icons.event_available_rounded),
              section('Rutinas fijas', 'Bloques que nunca se usan para recomendar (clases, trabajo, comidas…).', [
                RangeListEditor(
                  ranges: _routines,
                  onChanged: _changed,
                  withName: true,
                  addLabel: 'Añadir rutina',
                  emptyLabel: 'Sin rutinas.',
                  defaultStart: const TimeOfDay(hour: 12, minute: 0),
                  defaultEnd: const TimeOfDay(hour: 13, minute: 0),
                ),
              ], icon: Icons.repeat_rounded),
              section('Distribución de tareas', '"—" significa sin preferencia.', [
                toggle('Repartir tareas a lo largo del día', _distribution.spreadTasksAcrossDay, (v) {
                  _distribution = _copyDistribution(spread: () => v);
                  _changed();
                }),
                const SizedBox(height: 6),
                toggle('Agrupar tareas similares', _distribution.groupSimilarTasks, (v) {
                  _distribution = _copyDistribution(group: () => v);
                  _changed();
                }),
                const SizedBox(height: 6),
                toggle('Alternar esfuerzo alto y bajo', _distribution.alternateHighAndLowEffort, (v) {
                  _distribution = _copyDistribution(alternate: () => v);
                  _changed();
                }),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text('Pausa preferida entre tareas', style: AppText.body.copyWith(color: moody.textPrimary)),
                    ),
                    DropdownButton<int?>(
                      value: _distribution.preferredBreakMinutes,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('—')),
                        DropdownMenuItem(value: 0, child: Text('Sin pausa')),
                        DropdownMenuItem(value: 10, child: Text('10 min')),
                        DropdownMenuItem(value: 15, child: Text('15 min')),
                        DropdownMenuItem(value: 30, child: Text('30 min')),
                      ],
                      onChanged: (v) {
                        _distribution = _copyDistribution(breakMinutes: () => v);
                        _changed();
                      },
                    ),
                  ],
                ),
              ], icon: Icons.tune_rounded),
            ],
          ),
        ),
      ),
    );
  }

  static const _questionLabels = {
    'categorias': 'Categorías',
    'acuesta': 'Me acuesto',
    'levanta': 'Me levanto',
    'franjas': 'Rindo más',
    'dias': 'Días disponibles',
    'horario': 'Horario habitual',
    'rutinas': 'Bloques fijos',
  };

  static String _clock(int minutes) => TimeFormat.clockMinutes(minutes);

  TaskDistributionPreferences _copyDistribution({
    bool? Function()? spread,
    bool? Function()? group,
    bool? Function()? alternate,
    int? Function()? breakMinutes,
  }) => TaskDistributionPreferences(
    spreadTasksAcrossDay: spread == null ? _distribution.spreadTasksAcrossDay : spread(),
    groupSimilarTasks: group == null ? _distribution.groupSimilarTasks : group(),
    alternateHighAndLowEffort: alternate == null ? _distribution.alternateHighAndLowEffort : alternate(),
    preferredBreakMinutes: breakMinutes == null ? _distribution.preferredBreakMinutes : breakMinutes(),
    maximumConsecutiveHighEffortTasks: _distribution.maximumConsecutiveHighEffortTasks,
  );
}

/// Evolución de la energía reportada: una barra por cada uno de los últimos días.
class _EnergyHistory extends StatelessWidget {
  const _EnergyHistory({required this.logs});

  final List<DailyLog> logs;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final reported = logs.where((log) => log.energy != null).toList();
    final recent = reported.length <= 14 ? reported : reported.sublist(reported.length - 14);
    if (recent.isEmpty) {
      return Text('Aún no hay reportes.', style: AppText.body.copyWith(color: moody.textMuted));
    }
    return SizedBox(
      key: const ValueKey('energy-history'),
      height: 56,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final log in recent)
            Expanded(
              child: Tooltip(
                message: '${log.dateKey}: ${log.energy!.round()} %',
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  height: 6 + 50 * (log.energy! / 100),
                  decoration: BoxDecoration(
                    color: AppColors.leaf,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_profile.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../state/device_preferences.dart';
import '../theme/app_theme.dart';
import '../widgets/availability_setup_sheet.dart';
import '../widgets/demo_seed_section.dart';
import '../widgets/sync_section.dart';
import '../widgets/ui_kit.dart';
import 'flows.dart';
import 'onboarding_screen.dart';
import 'streak_screen.dart';

/// Perfil y preferencias: identidad, apariencia, disponibilidad, rutinas,
/// energía percibida, distribución de tareas y sincronización.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late UserProfile _base;
  late List<EditableRange> _availability;
  late List<EditableRange> _routines;
  late List<EditableRange> _high;
  late List<EditableRange> _low;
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
    _high = profile.perceivedHighEnergyPeriods.map(EditableRange.from).toList();
    _low = profile.perceivedLowEnergyPeriods.map(EditableRange.from).toList();
    _distribution = profile.taskDistributionPreferences;
    _dirty = false;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _changed() => setState(() => _dirty = true);

  List<EditableRange> get _all => [..._availability, ..._routines, ..._high, ..._low];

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
      perceivedHighEnergyPeriods: _high.map((r) => r.toRange()).toList(),
      perceivedLowEnergyPeriods: _low.map((r) => r.toRange()).toList(),
      taskDistributionPreferences: _distribution,
    );
    final result = await controller.saveProfile(profile, message: 'Perfil guardado.');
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
              section('Tú', controller.isGuest
                  ? 'Tu nombre aparece en el saludo. Como invitado se guarda solo en este dispositivo.'
                  : 'Tu nombre aparece en el saludo y se sincroniza con tu cuenta.', [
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
              section('Energía percibida', 'Cuándo sueles sentirte con más o menos energía. Influye en las preferencias del puntaje.', [
                Text('Más energía', style: AppText.caption.copyWith(color: AppColors.leaf)),
                RangeListEditor(ranges: _high, onChanged: _changed, addLabel: 'Añadir periodo', emptyLabel: 'Sin periodos.', defaultStart: const TimeOfDay(hour: 8, minute: 0), defaultEnd: const TimeOfDay(hour: 11, minute: 0)),
                const SizedBox(height: 6),
                Text('Menos energía', style: AppText.caption.copyWith(color: AppColors.amber)),
                RangeListEditor(ranges: _low, onChanged: _changed, addLabel: 'Añadir periodo', emptyLabel: 'Sin periodos.', defaultStart: const TimeOfDay(hour: 14, minute: 0), defaultEnd: const TimeOfDay(hour: 16, minute: 0)),
              ], icon: Icons.bolt_rounded),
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
    'dias': 'Días disponibles',
    'horario': 'Horario habitual',
    'energia_alta': 'Más energía',
    'energia_baja': 'Menos energía',
    'concentracion': 'Concentración',
    'organizacion': 'Organización',
    'pausa': 'Pausa',
    'rutinas': 'Bloques fijos',
  };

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

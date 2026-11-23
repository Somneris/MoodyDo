// Qué hace: 10 · Las preferencias que usa Moody: categorías y prioridades (C&A2),
//   sueño (C&A3), franjas productivas y rutinas (C&A4).
// Usado por: pantallas/s01_reposo/reposo.dart, pantallas/s09_progreso/modulos.dart,
//   pantallas/s10_cuenta/cuenta.dart
// Depende de: algorithm/category_rules.dart, models/category.dart,
//   models/user_profile.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s10_cuenta/categorias.dart,
//   pantallas/s10_cuenta/editores.dart, pantallas/s10_cuenta/rutinas.dart,
//   services/time_format.dart, state/app_controller.dart, paquete provider
// Notas: Las abre «Cuenta y ajustes»; sueño también desde el aviso AV6.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../algorithm/category_rules.dart';
import '../../models/category.dart';
import '../../models/user_profile.dart';
import '../../services/time_format.dart';
import '../../state/app_controller.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s10_cuenta/categorias.dart';
import '../s10_cuenta/editores.dart';
import '../s10_cuenta/rutinas.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../flujos.dart';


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
      why: 'Arrastra para ordenar por prioridad: la primera es la más importante para ti. Compararé ese orden con el tiempo que de verdad le dedicas.',
      onSave: CategoryRules.validate(_draft) == null ? () => _save(context, profile.copyWith(categories: _draft)) : null,
      child: CategoryOrderEditor(
        key: const ValueKey('profile-categories'),
        categories: _draft,
        onChanged: (next) => setState(() => _draft = next),
        onRename: (from, to) async {
          final controller = context.read<AppController>();
          final result = await controller.renameCategory(from, to);
          if (!context.mounted) return null;
          if (!result.ok) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
            return null;
          }
          final renamed = [for (final c in _draft) c.name == from ? c.copyWith(name: to.trim()) : c];
          setState(() => _draft = renamed);
          return renamed;
        },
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
    final controller = context.read<AppController>();
    final plans = controller.sleepPlansRecent;
    return _EditorPage(
      title: 'Sueño',
      // Desde AV6 o PM6b, arriba dice lo que Moody notó.
      why: plans >= 3
          ? 'Planificaste $plans veces en tu horario de sueño estas semanas. Si ahora te acuestas más tarde, ajústalo aquí.'
          : 'Estimo tu energía con él y planifico solo cuando estás despierto.',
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
    final controller = context.read<AppController>();
    final profile = controller.profile;
    // PR4: dónde completas de verdad (con al menos 5 completadas).
    final counts = <ProductivePeriod, int>{};
    for (final t in controller.tasks.where((t) => t.isCompleted && t.completedAt != null)) {
      counts.update(ProductivePeriod.ofHour(t.completedAt!.hour), (v) => v + 1, ifAbsent: () => 1);
    }
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    final top = total < 5 ? null : counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return _EditorPage(
      title: 'Franjas productivas',
      why: top == null || profile.productivePeriods.contains(top.key)
          ? 'Dejo ahí lo más exigente. Elige hasta ${UserProfile.maxProductivePeriods}.'
          : 'Completas ${top.value} de $total ${top.key.label.toLowerCase()}. Te sugiero esa franja; tú eliges y guardas.',
      onSave: () async {
        final sleep = profile.sleepWindow;
        if (sleep != null) {
          final choice = await askPeriodConflict(context, _draft, sleep);
          if (choice != 'keep' || !context.mounted) return;
        }
        await _save(context, profile.copyWith(productivePeriods: _draft));
      },
      child: PeriodPicker(selected: _draft, suggested: top?.key, onChanged: (next) => setState(() => _draft = next)),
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

/// Abre Sueño (C&A3), por ejemplo desde el aviso AV6 o desde Progreso.
Future<void> openSleepEditor(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _SleepEditor()));

/// Abre las franjas productivas (desde Progreso, PR4).
Future<void> openPeriodsEditor(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _PeriodsEditor()));

/// Abre Categorías y prioridades (C&A2), por ejemplo desde RE2.
Future<void> openCategoriesEditor(BuildContext context) {
  final profile = context.read<AppController>().profile;
  final categories = profile.categories.isEmpty ? CategoryRules.defaults() : profile.categories;
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _CategoriesEditor(initial: categories)));
}

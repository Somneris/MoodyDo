// Qué hace: 10 · Las preferencias que usa Moody: categorías y prioridades (C&A2),
//   sueño (C&A3), franjas productivas y rutinas (C&A4).
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart
// Depende de: algoritmo/reglas_de_categorias.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/cambio_rodante.dart, comun/componentes/hojas_y_ventanas.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   comun/navegacion/flujo_de_rutinas.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/categoria.dart, modelos/perfil.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   servicios/formato_de_hora.dart, paquete provider
// Notas: Las abre «Cuenta y ajustes»; sueño también desde el aviso AV6.
import '../../../comun/diseno/superficies.dart';
import '../../../comun/componentes/cambio_rodante.dart' show boldSpan;
import '../../../comun/navegacion/flujo_de_rutinas.dart';
import '../../crear/componentes/barra_de_crear.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../algoritmo/reglas_de_categorias.dart';
import '../../../modelos/categoria.dart';
import '../../../modelos/perfil.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/pagina_de_lista.dart' show ListEmpty, ListPage;
import '../componentes/editor_de_categorias.dart';
import '../componentes/editor_de_sueno_y_franjas.dart';
import '../componentes/lista_de_rutinas.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/componentes/hojas_y_ventanas.dart';
import '../../../comun/navegacion/flujos.dart';


/// Las preferencias que usa el algoritmo, como filas de «Cuenta y ajustes»:
/// (clave, icono, color, título, resumen, al tocar).
List<(String, IconData, Color, String, String, VoidCallback)> preferenceEntries(BuildContext context) {
  final controller = context.watch<AppController>();
  final profile = controller.profile;
  final categories = profile.categories.isEmpty ? CategoryRules.defaults() : profile.categories;
  final sleep = profile.sleepWindow;
  final active = CategoryRules.active(categories);
  return [
    (
      'pref-categories',
      Icons.sell_rounded,
      const Color(0xFF8660EE),
      'Categorías y prioridades',
      active.map((c) => c.name).join(' · '),
      () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _CategoriesEditor(initial: categories))),
    ),
    (
      'pref-sleep',
      Icons.bedtime_rounded,
      const Color(0xFF4B50CF),
      'Sueño',
      sleep == null ? 'Sin indicar' : '${TimeFormat.clockMinutes(sleep.bedMinute)} – ${TimeFormat.clockMinutes(sleep.wakeMinute)}',
      () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _SleepEditor())),
    ),
    (
      'pref-periods',
      Icons.wb_sunny_rounded,
      AppColors.amber,
      'Franjas productivas',
      profile.productivePeriods.isEmpty ? 'Sin elegir' : profile.productivePeriods.map((p) => p.label).join(' · '),
      () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _PeriodsEditor())),
    ),
    (
      'pref-routines',
      Icons.repeat_rounded,
      const Color(0xFF17A2B8),
      'Rutinas',
      profile.routines.isEmpty ? 'Ninguna' : profile.routines.map((r) => r.template.title).join(' · '),
      () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RoutinesScreen())),
    ),
  ];
}

/// Página de edición de una preferencia, con Guardar abajo si hace falta.
class _EditorPage extends StatelessWidget {
  const _EditorPage({required this.title, required this.why, required this.child, this.onSave, this.centered = false});

  /// El contenido al centro de la página.
  final bool centered;


  final String title;
  final String why;
  final Widget child;

  /// `null` mientras no haya cambios o no se pueda guardar.
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    // `caTop`: ‹ y el título grande sobre la luz azul, como en la propuesta de diseño.
    return ListPage(
      title: title,
      subtitle: why,
      centered: centered,
      backKey: const ValueKey('pref-back'),
      bottom: Padding(
        padding: context.pad(14, 4, 14, 12),
        child: MoodyButton(key: const ValueKey('pref-save'), label: 'Guardar', onPressed: onSave),
      ),
      children: [
        child,
      ],
    );
  }
}

/// Antes de guardar dice qué cambia.
Future<bool> _sure(BuildContext context, String what) => showMoodyConfirm(
  context,
  key: const ValueKey('pref-confirm'),
  confirmKey: const ValueKey('pref-confirm-yes'),
  title: '¿Guardar estos cambios?',
  text: '$what Lo que ya tienes planificado no se mueve.',
  confirm: 'Guardar',
  icon: Icons.tune_rounded,
);

Future<void> _save(BuildContext context, UserProfile updated, {required String what}) async {
  final controller = context.read<AppController>();
  final navigator = Navigator.of(context);
  if (!await _sure(context, what) || !context.mounted) return;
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
  late List<CategoryPreference> _saved = widget.initial;

  static String _order(List<CategoryPreference> list) => CategoryRules.active(list).map((c) => c.name).join('|');

  @override
  Widget build(BuildContext context) {
    final controller = context.read<AppController>();
    final profile = controller.profile;
    return _EditorPage(
      title: 'Categorías',
      why: 'Arrastra para ordenar por prioridad: la primera es la más importante para ti. Compararé ese orden con el tiempo que de verdad le dedicas.',
      // Solo si cambió el orden: lo demás se guarda al editar cada una.
      onSave: CategoryRules.validate(_draft) == null && _order(_draft) != _order(_saved)
          ? () => _save(context, profile.copyWith(categories: _draft), what: 'El nuevo orden de prioridades cambia mis recomendaciones.')
          : null,
      child: CategoryOrderEditor(
        key: const ValueKey('profile-categories'),
        categories: _draft,
        onChanged: (next) => setState(() => _draft = next),
        onRename: controller.renameCategory,
        // El nombre, el icono y el color se guardan de una vez.
        onEdited: (next) async {
          final result = await controller.savePlanningPreferences(controller.profile.copyWith(categories: next));
          if (!context.mounted) return;
          if (result.ok) setState(() => _saved = next);
          AppFlows.showResult(context, result.ok ? const ActionResult('Categoría guardada.') : result);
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
  late final SleepWindow? _saved = context.read<AppController>().profile.sleepWindow;
  late SleepWindow _sleep = _saved ?? sleepAt(bedMinute: 23 * 60, wakeMinute: 7 * 60);

  bool get _changed {
    final saved = _saved;
    return saved == null ||
        saved.bedtimeEarliest != _sleep.bedtimeEarliest ||
        saved.bedtimeLatest != _sleep.bedtimeLatest ||
        saved.wakeEarliest != _sleep.wakeEarliest ||
        saved.wakeLatest != _sleep.wakeLatest;
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.read<AppController>().profile;
    final controller = context.read<AppController>();
    final plans = controller.sleepPlansRecent;
    return _EditorPage(
      title: 'Sueño',
      centered: true,
      // Desde AV6 o PM6b, arriba dice lo que Moody notó.
      why: plans >= 3
          ? 'Planificaste $plans veces en tu horario de sueño estas semanas. Si ahora te acuestas más tarde, ajústalo aquí.'
          : 'Estimo tu energía con él y planifico solo cuando estás despierto.',
      onSave: !_changed || SleepTimesEditor.problemOf(_sleep) != null
          ? null
          : () async {
              final sleep = _sleep;
              final choice = await askPeriodConflict(context, profile.productivePeriods, sleep);
              if (choice != 'keep' || !context.mounted) return;
              await _save(context, profile.copyWith(sleepWindow: sleep), what: 'Tu horario de sueño cambia tu energía y las horas que te recomiendo.');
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
      centered: true,
      why: top == null || profile.productivePeriods.contains(top.key)
          ? 'Dejo ahí lo más exigente. Elige hasta ${UserProfile.maxProductivePeriods}.'
          : 'Completas ${top.value} de $total ${top.key.label.toLowerCase()}. Te sugiero esa franja; tú eliges y guardas.',
      onSave: setEquals(_draft, profile.productivePeriods) ? null : () async {
        final sleep = profile.sleepWindow;
        if (sleep != null) {
          final choice = await askPeriodConflict(context, _draft, sleep);
          if (choice != 'keep' || !context.mounted) return;
        }
        await _save(context, profile.copyWith(productivePeriods: _draft), what: 'Tus franjas cambian cuándo te recomiendo lo más exigente y cómo baja tu energía.');
      },
      child: PeriodPicker(selected: _draft, suggested: top?.key, onChanged: (next) => setState(() => _draft = next)),
    );
  }
}

/// Las rutinas: desde Cuenta y desde Listas.
class RoutinesScreen extends StatelessWidget {
  const RoutinesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final routines = controller.routines;
    return ListPage(
      title: 'Rutinas',
      subtitle: 'Tareas y eventos que se repiten. Escribe, por ejemplo: gimnasio cada martes a las 6 pm.',
      backKey: const ValueKey('pref-back'),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: InputBar(
          key: const ValueKey('routine-bar'),
          categories: controller.activeCategories,
          now: () => controller.now,
          onlyRoutines: true,
          onPlan: (_) async => false,
          onSaveNote: (_, _) async => false,
          onRoutine: (draft, rule) => RoutineFlows.save(context, draft, rule),
        ),
      ),
      children: [
        if (routines.isEmpty) const ListEmpty(title: 'Sin rutinas por ahora', message: 'Escribe una aquí abajo.'),
        if (routines.isNotEmpty) const _RoutinesNote(),
        RoutineList(
          routines: routines,
          categories: controller.activeCategories,
          onSave: (sheet, routine, edited, rule) async => await RoutineFlows.store(sheet, edited, rule, existing: routine) != null,
          onSaved: (routine) => RoutineFlows.review(context, controller.routineById(routine.id) ?? routine),
          onDelete: (routine) async {
            final result = await controller.deleteRoutine(routine.id);
            if (context.mounted) AppFlows.showResult(context, result);
          },
        ),
      ],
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

/// Cómo aparecen en el calendario, para que nadie piense que se acabaron.
class _RoutinesNote extends StatelessWidget {
  const _RoutinesNote();

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      key: const ValueKey('routines-note'),
      margin: EdgeInsets.only(bottom: context.px(8)),
      padding: context.pad(11, 9, 11, 9),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(14)), boxShadow: MoodySurface.shadow(context)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: context.px(14), color: const Color(0xFF17A2B8)),
          SizedBox(width: context.px(8)),
          Expanded(
            child: Text.rich(
              boldSpan(
                'Se repiten hasta que las quites. Para no llenar tu calendario, ves las de las **próximas 4 semanas**; si se repite solo algunos días del mes, las de los **próximos 3 meses**. Cada día que pasa se agregan las que siguen.',
                AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10), height: 1.35),
                color: moody.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Qué hace: 8 · Lo que Moody sabe de una categoría: cuánto le dedicas, cuánto
//   tardas y cuánto cumples.
// Usado por: pantallas/listas/pantallas/lista_de_categoria.dart
// Depende de: algoritmo/conclusiones.dart, algoritmo/memoria_por_categoria.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart,
//   modelos/categoria.dart, modelos/perfil.dart,
//   pantallas/agenda/componentes/fila_de_actividad.dart,
//   servicios/limpieza_de_lo_antiguo.dart, paquete provider
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';

import '../../../algoritmo/memoria_por_categoria.dart';
import '../../../algoritmo/conclusiones.dart';
import '../../../modelos/categoria.dart';
import '../../../modelos/actividad.dart';
import '../../../modelos/perfil.dart';
import '../../../servicios/limpieza_de_lo_antiguo.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import '../../agenda/componentes/fila_de_actividad.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/navegacion/flujos.dart';

class CategoryDetailScreen extends StatefulWidget {
  const CategoryDetailScreen({super.key, required this.category});

  final String category;

  @override
  State<CategoryDetailScreen> createState() => _CategoryDetailScreenState();
}

class _CategoryDetailScreenState extends State<CategoryDetailScreen> {
  /// Semanas hacia atrás; `null` muestra todos los registros conservados.
  int? _weekOffset;
  late String _name = widget.category;

  Future<void> _rename() async {
    final controller = context.read<AppController>();
    final next = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(name: _name),
    );
    if (next == null || !mounted) return;
    final result = await controller.renameCategory(_name, next);
    if (!mounted) return;
    if (result.ok) setState(() => _name = next.trim());
    AppFlows.showResult(context, result);
  }

  static String _hours(double minutes) {
    if (minutes < 60) return '${minutes.round()} min';
    final hours = minutes / 60;
    return '${hours.toStringAsFixed(hours % 1 == 0 ? 0 : 1)} h';
  }

  static String _percent(double? ratio) => ratio == null ? '—' : '${(ratio * 100).round()} %';

  static String _period(String? name) {
    for (final period in ProductivePeriod.values) {
      if (period.name == name) return period.label;
    }
    return '—';
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final name = _name;
    final stats = CategoryMemory(controller.profile).statsFor(name) ?? CategoryStats(category: name);
    final totalInvested = controller.profile.history.categoryStats.fold<double>(
      0,
      (sum, entry) => sum + entry.investedMinutes,
    );
    CategoryPreference? preference;
    for (final category in controller.profile.categories) {
      if (category.name == name) preference = category;
    }
    final insights = const InsightEngine().forCategory(stats);

    final now = controller.now;
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final offset = _weekOffset;
    final weekStart = offset == null ? null : DateTime(monday.year, monday.month, monday.day - 7 * offset);
    final weekEnd = weekStart == null ? null : DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
    DateTime? when(Task task) => task.completedAt ?? task.resolvedAt ?? task.scheduledDate;
    final tasks = controller.tasks.where((task) {
      if (task.category?.trim().toLowerCase() != name.trim().toLowerCase() || task.isNote) return false;
      if (weekStart == null) return true;
      final moment = when(task);
      return moment != null && !moment.isBefore(weekStart) && moment.isBefore(weekEnd!);
    }).toList()..sort((a, b) => (when(b) ?? now).compareTo(when(a) ?? now));

    final mean = stats.meanErrorMinutes;
    final responses = stats.energyGood + stats.energySame + stats.energyTired;
    final metrics = <(String, String)>[
      ('Quieres dedicarle', preference == null ? '—' : '${preference.sharePercent} %'),
      (
        'Le has dedicado',
        totalInvested == 0
            ? '—'
            : '${_hours(stats.investedMinutes)} · ${(stats.investedMinutes / totalInvested * 100).round()} %',
      ),
      ('Sueles estimar', stats.averageEstimatedMinutes == null ? '—' : _hours(stats.averageEstimatedMinutes!)),
      ('Sueles tardar', stats.averageActualMinutes == null ? '—' : _hours(stats.averageActualMinutes!)),
      ('Error promedio', mean == null ? '—' : '${mean >= 0 ? '+' : ''}${mean.round()} min'),
      ('Cumplimiento', _percent(stats.completionRate)),
      ('A tiempo', _percent(stats.punctualityRate)),
      ('Reprogramaciones', '${stats.rescheduled}'),
      ('Sin realizar', '${stats.notDone}'),
      ('Canceladas', '${stats.cancelled}'),
      (
        'Satisfacción esperada',
        stats.averageSatisfaction == null ? '—' : '${stats.averageSatisfaction!.toStringAsFixed(1)} / 5',
      ),
      ('Respuestas de energía', responses == 0 ? '—' : '${stats.energyGood} bien · ${stats.energySame} igual · ${stats.energyTired} cansado'),
      ('Mejor franja', _period(stats.bestPeriod)),
    ];

    return Scaffold(
      backgroundColor: moody.background,
      appBar: AppBar(
        backgroundColor: moody.background,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text(_name, style: AppText.sectionTitle.copyWith(color: moody.textPrimary)),
        actions: [
          if (preference != null)
            IconButton(
              key: const ValueKey('category-rename'),
              tooltip: 'Renombrar',
              onPressed: _rename,
              icon: const Icon(Icons.edit_rounded),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            key: const ValueKey('category-detail'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              MoodyCard(
                child: Column(
                  children: [
                    for (final (label, value) in metrics)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: Text(label, style: AppText.caption.copyWith(color: moody.textSecondary))),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                value,
                                textAlign: TextAlign.right,
                                style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(9.2)),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              for (final insight in insights) ...[
                const SizedBox(height: 10),
                MoodyCard(
                  color: AppColors.electricBlue.withValues(alpha: 0.07),
                  depth: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(insight.text, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(insight.evidence, style: AppText.caption.copyWith(color: moody.textSecondary)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Text(
                'Actividades',
                textAlign: TextAlign.center,
                style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: context.px(11.2)),
              ),
              Text(
                'Solo se conservan ${RetentionService.keptDays} días tras cerrarse. Las métricas de arriba no se pierden.',
                key: const ValueKey('retention-notice'),
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(color: moody.textSecondary),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    key: const ValueKey('week-previous'),
                    tooltip: 'Semana anterior',
                    onPressed: () => setState(() => _weekOffset = (offset ?? -1) + 1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  ChoiceChip(
                    key: const ValueKey('week-all'),
                    showCheckmark: false,
                    label: Text(weekStart == null ? 'Todas' : 'Semana del ${TaskLabels.day(weekStart, today: now)}'),
                    selected: weekStart == null,
                    onSelected: (_) => setState(() => _weekOffset = null),
                  ),
                  IconButton(
                    key: const ValueKey('week-next'),
                    tooltip: 'Semana siguiente',
                    onPressed: offset == null || offset <= -4
                        ? null
                        : () => setState(() => _weekOffset = offset - 1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (tasks.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Nada por aquí.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textMuted)),
                )
              else
                for (final task in tasks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TaskTile(
                      task: task,
                      showDay: true,
                      onOpen: () => AppFlows.openTask(context, task),
                      onToggleComplete: () => AppFlows.toggleComplete(context, task),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// El diálogo es dueño de su controlador: lo libera al terminar su animación de
/// salida, no al cerrarse.
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.name});

  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _field = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Renombrar categoría'),
    content: TextField(
      key: const ValueKey('category-rename-field'),
      controller: _field,
      textCapitalization: TextCapitalization.sentences,
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(
        key: const ValueKey('category-rename-save'),
        onPressed: () => Navigator.pop(context, _field.text),
        child: const Text('Guardar'),
      ),
    ],
  );
}

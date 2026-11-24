// Qué hace: 9 · Páginas de los indicadores (PI1–PI3).
// Usado por: pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/emoji.dart, comun/componentes/hoja_de_actividades.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, modelos/actividad.dart,
//   pantallas/progreso/componentes/icono_brillante.dart
import '../../../comun/componentes/emoji.dart';
import 'package:flutter/material.dart';


import '../../../comun/componentes/pagina_de_lista.dart';

import '../../../comun/diseno/escala.dart';

import '../../../modelos/actividad.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/hoja_de_actividades.dart' show ActivityEntry;
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../componentes/icono_brillante.dart';

/// Página completa de un indicador del Perfil: una cabecera grande con su
/// icono animado, la cifra, la explicación en palabras, el resumen y las
/// listas de actividades que la justifican (con iconos).
class IndicatorPage extends StatelessWidget {
  const IndicatorPage({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.sections,
    required this.onOpen,
    this.explanation,
    this.summary,
    this.trailing,
    this.header,
    this.compare,
    this.collapsed = false,
    this.empty = 'Aún no hay actividades que mostrar.',
    this.flame = false,
  });

  final String title;
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final String? explanation;
  final Widget? summary;
  final List<(String, List<ActivityEntry>)> sections;
  final void Function(Task task) onOpen;
  final Widget Function(BuildContext context)? trailing;

  /// Arriba (la semana o los 30 días) y bajo la explicación (la comparación).
  final Widget? header;
  final Widget? compare;

  /// Las listas empiezan plegadas.
  final bool collapsed;
  final String empty;

  /// La racha activa: el icono brilla como una llama.
  final bool flame;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final visible = sections.where((section) => section.$2.isNotEmpty).toList();
    // PI1–PI3: la luz de su color; la explicación también va sobre ella.
    return ListPage(
      key: ValueKey('indicator-page-$title'),
      title: title,
      color: color,
      hero: (explanation == null ? 118 : 168) + (header == null ? 0 : 40) + (compare == null ? 0 : 30),
      children: [
        if (header != null) Padding(padding: EdgeInsets.only(bottom: context.px(10)), child: Center(child: header)),
        Center(
          child: MoodyEmoji(icon, color: Colors.white, size: context.px(58)),
        ),
        SizedBox(height: context.px(6)),
        Center(
          child: GlowingNumber(value: value, color: Colors.white, fontSize: context.px(30)),
        ),
        Center(
          child: Text(
            label.toUpperCase(),
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .85), fontWeight: FontWeight.w900, letterSpacing: context.px(.8), fontSize: context.px(9.5)),
          ),
        ),
        if (explanation != null) ...[
          const SizedBox(height: 14),
          Text(
            explanation!,
            key: const ValueKey('indicator-explanation'),
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .92), fontSize: context.px(11), height: 1.35),
          ),
        ],
        if (compare != null) Padding(padding: EdgeInsets.only(top: context.px(8)), child: Center(child: compare)),
        if (summary != null) ...[const SizedBox(height: 14), summary!],
        const SizedBox(height: 16),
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
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: ValueKey('section-$name'),
                tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                childrenPadding: EdgeInsets.zero,
                title: Text(
                  name,
                  style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(9.8)),
                ),
                trailing: Text('${entries.length}', style: AppText.pill.copyWith(color: moody.textSecondary)),
                children: [for (final entry in entries) _EntryTile(entry: entry, onOpen: onOpen)],
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(9.8)),
                    ),
                  ),
                  Text('${entries.length}', style: AppText.pill.copyWith(color: moody.textSecondary)),
                ],
              ),
            ),
            for (final entry in entries) _EntryTile(entry: entry, onOpen: onOpen),
          ],
        if (trailing != null) ...[const SizedBox(height: 14), trailing!(context)],
      ],
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.onOpen});

  final ActivityEntry entry;
  final void Function(Task task) onOpen;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = TaskLabels.categoryColor(entry.category);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: moody.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: entry.task == null ? null : () => onOpen(entry.task!),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.16)),
                  child: Icon(entry.icon ?? TaskLabels.categoryIcon(entry.category), size: 17, color: color),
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
                        style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(9.2)),
                      ),
                      Text(
                        entry.detail,
                        style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9)),
                      ),
                    ],
                  ),
                ),
                if (entry.task != null) Icon(Icons.chevron_right_rounded, size: 18, color: moody.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

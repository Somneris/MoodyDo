// Qué hace: 10 · Rutinas (C&A4): cada una con sus días y horas.
// Usado por: pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart,
//   pantallas/cuenta/componentes/editor_de_rutina.dart
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import 'editor_de_rutina.dart';

/// Rutinas (C&A4) u horarios: un grupo con una fila por cada uno (icono,
/// nombre, «L–D 12–13» y ›) y, abajo, «Agregar rutina». Al tocar una fila se
/// edita en una ventana, sin formularios siempre desplegados.
class RangeListEditor extends StatelessWidget {
  const RangeListEditor({
    super.key,
    required this.ranges,
    required this.onChanged,
    this.withName = false,
    this.addLabel = 'Añadir horario',
    this.emptyLabel = 'Sin horarios.',
    this.showAdd = true,
  });

  /// El botón de agregar va aquí (en la configuración inicial va abajo).
  final bool showAdd;

  final List<EditableRange> ranges;
  final VoidCallback onChanged;

  /// Las rutinas llevan nombre; los horarios de disponibilidad, no.
  final bool withName;
  final String addLabel;
  final String emptyLabel;

  Future<void> _edit(BuildContext context, EditableRange? range) async {
    final result = await showRangeEditor(context, range: range, withName: withName);
    if (result == null) return;
    if (result.delete) {
      ranges.remove(range);
    } else if (range == null) {
      ranges.add(result.range!);
    } else {
      ranges[ranges.indexOf(range)] = result.range!;
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget row(EditableRange range, bool first) {
      final named = withName && range.name.trim().isNotEmpty;
      return InkWell(
        key: ValueKey('range-${range.name.isEmpty ? range.hoursLabel : range.name}'),
        onTap: () => _edit(context, range),
        child: Container(
          padding: context.pad(11, 8, 11, 8),
          decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: moody.stroke))),
          child: Row(
            children: [
              Container(
                width: context.px(22),
                height: context.px(22),
                decoration: BoxDecoration(color: const Color(0xFF17A2B8).withValues(alpha: .15), borderRadius: BorderRadius.circular(context.px(7))),
                child: Icon(named ? routineIcon(range.name, range.icon) : Icons.schedule_rounded, size: context.px(12), color: const Color(0xFF17A2B8)),
              ),
              SizedBox(width: context.px(9)),
              Expanded(
                child: Text(
                  named ? range.name : range.daysLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5)),
                ),
              ),
              SizedBox(width: context.px(9)),
              Text(
                named ? compactRange(range) : range.hoursLabel,
                style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(10.5)),
              ),
              SizedBox(width: context.px(6)),
              Icon(Icons.chevron_right_rounded, size: context.px(14), color: moody.textMuted),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ranges.isEmpty)
          Container(
            padding: context.pad(12, 14, 12, 14),
            decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: MoodySurface.shadow(context)),
            child: Text(emptyLabel, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11))),
          )
        else
          // `.group`: una tarjeta blanca y flotante con filas finas.
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: MoodySurface.shadow(context)),
            child: Material(
              type: MaterialType.transparency,
              child: Column(children: [for (final (i, range) in ranges.indexed) row(range, i == 0)]),
            ),
          ),
        if (showAdd) ...[
          SizedBox(height: context.px(12)),
          MoodyButton.secondary(key: const ValueKey('range-add'), label: addLabel, onPressed: () => _edit(context, null)),
        ],
      ],
    );
  }
}

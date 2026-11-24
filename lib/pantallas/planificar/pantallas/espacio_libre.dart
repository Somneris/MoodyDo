// Qué hace: P3 · El espacio que quedó libre: se marca una opción, se confirma abajo
//   y se ve por qué tiene esa nota.
// Usado por: comun/navegacion/flujos.dart
// Depende de: algoritmo/nota_por_pilares.dart, algoritmo/reglas_por_pilares.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/sesion_con_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/navegacion/abrir_sesion_con_moody.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart
import '../../../comun/diseno/superficies.dart';
import 'package:flutter/material.dart';

import '../../../algoritmo/nota_por_pilares.dart';
import '../../../algoritmo/reglas_por_pilares.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/componentes/sesion_con_moody.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/navegacion/abrir_sesion_con_moody.dart';
import '../../crear/componentes/campos_y_selectores.dart' show formatDuration;
import 'ver_por_que.dart';

/// Se toca una para marcarla; abajo se confirma o se ve por qué.
class FreedSlotSession extends StatefulWidget {
  const FreedSlotSession({super.key, required this.freed, required this.eyebrow, required this.detail, required this.notes});

  final FreedSlotOffer freed;
  final String eyebrow;
  final String detail;

  /// La razón de cada opción.
  final List<String> notes;

  @override
  State<FreedSlotSession> createState() => _FreedSlotSessionState();
}

class _FreedSlotSessionState extends State<FreedSlotSession> {
  /// Lo marcado: una, o las dos primeras juntas.
  List<FreedOption> _chosen = const [];

  @override
  Widget build(BuildContext context) {
    final freed = widget.freed;
    Widget card(String key, String label, List<FreedOption> value, String detail, {String? note, IconData icon = Icons.schedule_rounded, bool recommended = false}) {
      final selected = _chosen.length == value.length && value.every(_chosen.contains);
      return Padding(
        padding: EdgeInsets.only(bottom: context.px(DesignSizes.optionGap)),
        child: MoodyOption(
          key: ValueKey(key),
          label: label,
          detail: detail,
          note: note,
          icon: selected ? Icons.check_circle_rounded : icon,
          recommended: recommended,
          selected: selected,
          onTap: () => setState(() => _chosen = value),
        ),
      );
    }

    return SessionScaffold(
      key: const ValueKey('freed-slot'),
      eyebrow: widget.eyebrow,
      message: 'Aprovecha este espacio libre',
      detail: widget.detail,
      orb: OrbMood.done,
      tone: StageTone.green,
      confirmClose: false,
      actions: [
        if (_chosen.isNotEmpty) ...[
          MoodyButton(key: const ValueKey('freed-confirm'), label: 'Confirmar', onPressed: () => Navigator.pop(context, _chosen)),
          MoodyButton.secondary(key: const ValueKey('freed-why'), label: 'Ver por qué', onPressed: () => showFreedWhy(context, _chosen)),
        ],
        MoodyButton.link(key: const ValueKey('freed-later'), label: 'Ahora no', onPressed: () => Navigator.pop(context)),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, option) in freed.options.indexed)
            card('freed-$i', option.task.title, [option], '**${option.score.label}** de 10 · ${formatDuration(option.minutes)}', note: widget.notes[i], recommended: i == 0 && !freed.anyOf),
          if (freed.both case (final a, final b)) card('freed-both', 'Las dos', [a, b], 'caben juntas: ${formatDuration(a.minutes + b.minutes)}', icon: Icons.done_all_rounded),
        ],
      ),
    );
  }
}

/// Por qué ponerla ahí tiene esa nota: los puntos de cada pilar y, si ya tenía
/// hora, cuánto cambia frente a donde está.
Future<void> showFreedWhy(BuildContext context, List<FreedOption> options) => openMoodySession<void>(
  context,
  (_) => Builder(
    builder: (context) => SessionScaffold(
      key: const ValueKey('freed-why-sheet'),
      eyebrow: 'Espacio libre',
      message: options.length == 1 ? 'Por qué ${options.single.task.title} tiene ${options.single.score.label}' : 'Por qué tienen esa nota',
      detail: options.every((o) => o.current == null) ? null : 'A la derecha, cuánto cambia frente a donde está ahora.',
      orb: OrbMood.learn,
      tone: StageTone.purple,
      confirmClose: false,
      actions: [MoodyButton.secondary(key: const ValueKey('freed-why-back'), label: 'Volver a las opciones', onPressed: () => Navigator.pop(context))],
      body: Container(
        padding: context.pad(10, 6, 10, 2),
        decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: MoodySurface.shadow(context)),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in options) ...[
            if (options.length > 1) pillarRow(context, '', option.task.title, '', option.score.label, null, false, bold: true),
            for (final p in option.score.pillars) pillarRow(context, '${p.number}', p.name, p.reason, formatScore(p.points), _change(option, p), false, other: _current(option, p)),
            if (options.length == 1)
              pillarRow(context, '', 'Total', '', option.score.label, option.current == null ? null : scoreDelta(option.score.total - option.current!.total), false, bold: true),
            SizedBox(height: context.px(10)),
          ],
        ],
      ),
      ),
    ),
  ),
);

/// Lo mismo, donde está ahora.
String? _current(FreedOption option, PillarPoints p) {
  for (final other in option.current?.pillars ?? const <PillarPoints>[]) {
    if (other.number == p.number && other.reason != p.reason) return 'Donde está ahora: ${other.reason[0].toLowerCase()}${other.reason.substring(1)}';
  }
  return null;
}

String? _change(FreedOption option, PillarPoints p) {
  final now = option.current;
  if (now == null) return null;
  for (final other in now.pillars) {
    if (other.number == p.number) return scoreDelta(p.points - other.points);
  }
  return '—';
}

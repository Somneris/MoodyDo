// Qué hace: 7 · Una actividad en el mes o la semana: su color, la hora atrasada y
//   la bolita.
// Usado por: pantallas/agenda/componentes/rejilla_del_dia.dart,
//   pantallas/agenda/componentes/vista_mes.dart,
//   pantallas/agenda/componentes/vista_semana.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/tema.dart,
//   pantallas/agenda/componentes/rejilla_del_dia.dart,
//   servicios/formato_de_hora.dart
import 'package:flutter/material.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/diseno/tema.dart';
import 'rejilla_del_dia.dart' show RoutineBlock;
import '../../../comun/componentes/botones_y_tarjetas.dart';

/// Qué se muestra en una tarjeta del mes.
enum AgendaKind { event, task, routine }

/// Una actividad resumida para la vista mensual.
class AgendaItem {
  const AgendaItem({required this.title, required this.kind, this.start, this.done = false, this.late = false, this.category, this.id, this.routine});

  /// La rutina, para poder editarla.
  final RoutineBlock? routine;

  final String title;
  final AgendaKind kind;

  /// Hora de inicio; `null` si no tiene.
  final DateTime? start;
  final bool done;

  /// Atrasada (desde el día siguiente): su hora va sobre naranja.
  final bool late;

  /// Da el color de la raya.
  final String? category;
  final String? id;
}

/// El naranja de lo atrasado, el mismo en claro y en oscuro. Va de fondo con
/// letra blanca; es el naranja de la app, un poco más hondo para que se lea.
const lateFill = Color(0xFFF79A12);

/// Fondo y letra de las rutinas: siempre los mismos, discretos pero legibles.
(Color, Color) routineColors(BuildContext context) => context.moody.isDark ? (const Color(0xFF2B3443), const Color(0xFFD3DAE6)) : (const Color(0xFFDFE5EE), const Color(0xFF3E4A5C));

/// El color de una actividad: el de su categoría, como en el día y las listas.
Color agendaColor(BuildContext context, AgendaItem item) => item.kind == AgendaKind.routine || item.category == null ? context.moody.textMuted : TaskLabels.categoryColor(item.category);

/// La etiqueta de lo atrasado: la hora sobre naranja (sin hora, un «!»). Con
/// [mark], lleva además el «!» antes de la hora.
class LateTag extends StatelessWidget {
  const LateTag({super.key, required this.text, required this.style, this.mark = false});

  final String text;
  final TextStyle style;
  final bool mark;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Atrasada',
    child: Container(
      key: const ValueKey('agenda-late'),
      padding: EdgeInsets.symmetric(horizontal: style.fontSize! * .35, vertical: style.fontSize! * .06),
      decoration: BoxDecoration(color: lateFill, borderRadius: BorderRadius.circular(style.fontSize! * .32)),
      child: Text(
        text.isEmpty ? '!' : (mark ? '! $text' : text),
        maxLines: 1,
        softWrap: false,
        style: style.copyWith(color: Colors.white, fontWeight: FontWeight.w900, decoration: TextDecoration.none),
      ),
    ),
  );
}

/// La tarjeta del mes y de la semana: el fondo y la raya con el color de la
/// categoría.
class AgendaCard extends StatelessWidget {
  const AgendaCard({super.key, required this.item, required this.radius, required this.bar, required this.padding, required this.child});

  final AgendaItem item;
  final double radius;
  final double bar;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final dark = moody.isDark;
    final routine = item.kind == AgendaKind.routine;
    final fill = routine ? routineColors(context).$1 : agendaColor(context, item).withValues(alpha: dark ? .28 : .15);
    return Opacity(
      opacity: item.done ? .5 : 1,
      child: Container(
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(radius)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            children: [
              if (!routine)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: bar,
                  child: ColoredBox(key: item.id == null ? null : ValueKey('agenda-bar-${item.id}'), color: agendaColor(context, item)),
                ),
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// La bolita de marcar de una tarea (con ✓ si está hecha).
class AgendaMark extends StatelessWidget {
  const AgendaMark({super.key, required this.item, required this.size});

  final AgendaItem item;
  final double size;

  @override
  Widget build(BuildContext context) => Icon(
    item.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
    key: item.id == null ? null : ValueKey('agenda-mark-${item.id}'),
    size: size,
    color: agendaColor(context, item),
    semanticLabel: item.done ? 'Tarea hecha' : 'Tarea',
  );
}

/// «9:00» o «9:30 p. m.» abreviado a «9:30p» para que quepa.
String shortClock(DateTime value) => TimeFormat.clock(value).replaceAll(' a.m.', 'a').replaceAll(' p.m.', 'p');

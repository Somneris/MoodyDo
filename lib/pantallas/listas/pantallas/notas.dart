// Qué hace: 8 · Notas (LIS3): las cosas sin fecha ni hora (notas, y tareas o
//   eventos sin día), con la sugerencia de planificar una.
// Usado por: pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, modelos/actividad.dart,
//   servicios/formato_de_hora.dart, paquete provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../modelos/actividad.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/navegacion/flujos.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/pagina_de_lista.dart';

/// LIS3 · Notas: las cosas sin fecha ni hora (notas, y tareas o eventos sin
/// día), con su tipo y su categoría. Tocar una abre su detalle, que ofrece
/// planificarla, completarla o cambiarla. Abajo, si hoy queda tiempo libre,
/// Moody propone planificar una; y el campo para escribir una nota.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _field = TextEditingController();

  /// Las más recientes primero.
  static DateTime _moment(Task note) => note.createdAt ?? note.updatedAt ?? DateTime(2000);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _field.text.trim();
    if (text.isEmpty) return;
    final result = await AppFlows.saveNote(context, text);
    if (result && mounted) {
      _field.clear();
      FocusScope.of(context).unfocus();
    }
  }

  /// «Tarea · Estudio», «Evento · Ocio» o «Nota · Creada hoy · 08:00».
  String _line(Task note) {
    if (!note.isNote) return '${note.isEvent ? 'Evento' : 'Tarea'}${note.category == null ? '' : ' · ${note.category}'}';
    final moment = note.createdAt ?? note.updatedAt;
    final when = moment == null ? '' : ' · ${note.createdAt == null ? 'Modificada' : 'Creada'} ${TaskLabels.day(moment).toLowerCase()} · ${TimeFormat.clock(moment)}';
    return 'Nota${note.category == null ? '' : ' · ${note.category}'}$when';
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final notes = [...controller.notes]..sort((a, b) => _moment(b).compareTo(_moment(a)));
    final free = controller.freeMinutesToday;
    final suggestion = free >= 60 ? notes.where((n) => !n.isEvent).firstOrNull : null;
    return ListPage(
      key: const ValueKey('notes-screen'),
      title: 'Notas',
      subtitle: 'Cosas sin fecha ni hora · no se planifican',
      tone: StageTone.purple,
      bottom: SafeArea(
        top: false,
        child: Container(
          padding: context.pad(12, 6, 12, 8),
          decoration: BoxDecoration(color: moody.background, border: Border(top: BorderSide(color: moody.stroke))),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('note-new'),
                  controller: _field,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _add(),
                  style: AppText.body.copyWith(fontSize: context.px(11.5)),
                  decoration: const InputDecoration(isDense: true, hintText: 'Escribe una nota'),
                ),
              ),
              SizedBox(width: context.px(6)),
              IconButton.filled(key: const ValueKey('note-add'), tooltip: 'Guardar nota', onPressed: _add, icon: const Icon(Icons.add_rounded)),
            ],
          ),
        ),
      ),
      children: [
        if (notes.isEmpty)
          const ListEmpty(title: 'Aún no tienes notas', message: 'Escríbela aquí, elige «Nota» en la barra o «Sin fecha» al planificar.')
        else
          Container(
            key: const ValueKey('notes-list'),
            padding: context.pad(6, 2, 6, 2),
            decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: MoodySurface.shadow(context)),
            child: Column(
              children: [
                for (final note in notes)
                  ListRow(
                    key: ValueKey('note-${note.id}'),
                    task: note,
                    line: _line(note),
                    lineKey: ValueKey('note-date-${note.id}'),
                    onTap: () => AppFlows.openTask(context, note),
                  ),
              ],
            ),
          ),
        // AV5 dentro de Notas: hoy queda tiempo y hay algo para planificar.
        if (suggestion != null)
          Padding(
            padding: EdgeInsets.only(top: context.px(14)),
            child: Container(
              key: const ValueKey('notes-suggestion'),
              padding: context.pad(11, 11, 11, 9),
              decoration: BoxDecoration(
                color: MoodySurface.card(context),
                borderRadius: BorderRadius.circular(context.px(18)),
                boxShadow: [BoxShadow(color: AppColors.electricBlue.withValues(alpha: .3), blurRadius: context.px(28), spreadRadius: -context.px(10), offset: Offset(0, context.px(10)))],
              ),
              child: Column(
                children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: 'Hoy te quedan ${free >= 120 ? '${free ~/ 60} h' : '${free ~/ 60} h ${free % 60 == 0 ? '' : '${free % 60} min'}'.trim()} libres. ¿Planificamos '),
                      TextSpan(text: suggestion.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                      const TextSpan(text: '?'),
                    ]),
                    textAlign: TextAlign.center,
                    style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11.5)),
                  ),
                  SizedBox(height: context.px(7)),
                  MoodyButton.secondary(
                    key: const ValueKey('notes-plan'),
                    label: 'Planificar',
                    onPressed: () => AppFlows.plan(context, suggestion.copyWith(isNote: false, scheduledDate: DateTime(controller.now.year, controller.now.month, controller.now.day))),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

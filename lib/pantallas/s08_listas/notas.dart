// Qué hace: 8 · Notas (LIS3): cosas sin fecha.
// Usado por: pantallas/s01_reposo/reposo.dart, pantallas/s08_listas/listas.dart
// Depende de: models/task.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, services/time_format.dart,
//   state/app_controller.dart, paquete provider
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';
import 'package:provider/provider.dart';

import '../../models/task.dart';
import '../../services/time_format.dart';
import '../../state/app_controller.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../flujos.dart';

/// Lista de notas con su contenido y fecha de creación. Se pueden crear aquí o
/// desde el selector de tipo de la barra. No son actividades planificadas.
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

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final notes = [...controller.notes]..sort((a, b) => _moment(b).compareTo(_moment(a)));
    return Scaffold(
      backgroundColor: moody.background,
      appBar: AppBar(
        backgroundColor: moody.background,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text('Notas', style: AppText.sectionTitle.copyWith(color: moody.textPrimary)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              Expanded(
                child: notes.isEmpty
                    ? const EmptyState(
                        icon: Icons.sticky_note_2_outlined,
                        title: 'Aún no tienes notas',
                        message: 'Escríbela aquí o elige «Nota» en la barra de creación.',
                      )
                    : ListView.separated(
                        key: const ValueKey('notes-list'),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: notes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final note = notes[index];
                          final moment = note.createdAt ?? note.updatedAt;
                          return MoodyCard(
                            key: ValueKey('note-${note.id}'),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            depth: 2,
                            onTap: () => AppFlows.openTask(context, note),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(note.title, style: AppText.body.copyWith(color: moody.textPrimary)),
                                if (moment != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      '${note.createdAt == null ? 'Modificada' : 'Creada'} ${TaskLabels.day(moment)} · ${TimeFormat.clock(moment)}',
                                      key: ValueKey('note-date-${note.id}'),
                                      style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(7.9)),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              // Abajo, como un chat: queda sobre el teclado al escribir.
              SafeArea(
                top: false,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: moody.background,
                    border: Border(top: BorderSide(color: moody.stroke)),
                  ),
                  child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('note-new'),
                        controller: _field,
                        textCapitalization: TextCapitalization.sentences,
                        onSubmitted: (_) => _add(),
                        decoration: const InputDecoration(isDense: true, hintText: 'Escribe una nota'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      key: const ValueKey('note-add'),
                      tooltip: 'Guardar nota',
                      onPressed: _add,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

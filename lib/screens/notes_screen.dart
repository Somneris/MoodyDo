// Qué hace: Lista de anotaciones con su contenido y fecha de creación.
// Usado por: screens/profile_screen.dart
// Depende de: models/task.dart, screens/flows.dart, services/time_format.dart,
//   state/app_controller.dart, theme/app_theme.dart, widgets/ui_kit.dart, paquete
//   provider
// Notas: Se abre desde Perfil. Abrir una nota permite convertirla o eliminarla.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../services/time_format.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';
import 'flows.dart';

/// Lista completa de anotaciones. No son actividades planificadas, así que solo
/// muestran su contenido y cuándo se crearon.
class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key});

  /// Las más recientes primero.
  static DateTime _moment(Task note) => note.createdAt ?? note.updatedAt ?? DateTime(2000);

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
          child: notes.isEmpty
              ? const EmptyState(
                  icon: Icons.sticky_note_2_outlined,
                  title: 'Aún no tienes notas',
                  message: 'Escribe algo en la barra de creación y elige «Guardar como nota».',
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
                                style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

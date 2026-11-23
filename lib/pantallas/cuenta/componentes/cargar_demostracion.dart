// Qué hace: 10 · Cargar la semana de prueba (solo en desarrollo).
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/hojas_y_ventanas.dart, comun/diseno/tema.dart,
//   demostracion/cargar_datos_de_prueba.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart, paquete provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../demostracion/cargar_datos_de_prueba.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/hojas_y_ventanas.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';

/// Carga de la demo en la cuenta designada. Invisible en cualquier otra
/// cuenta, en modo invitado o sin Firebase.
class DemoSeedSection extends StatefulWidget {
  const DemoSeedSection({super.key});

  @override
  State<DemoSeedSection> createState() => _DemoSeedSectionState();
}

class _DemoSeedSectionState extends State<DemoSeedSection> {
  bool _busy = false;
  String? _result;

  Future<void> _seed() async {
    final session = context.read<SessionController>();
    final controller = context.read<AppController>();
    final remote = session.backend?.remote;
    final uid = session.uid;
    if (remote == null || uid == null) return;
    final confirmed = await showMoodyDialog<bool>(
      context,
      builder: (dialogContext) => SheetScaffold(
        title: '¿Cargar datos de demostración?',
        icon: Icons.science_rounded,
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Cargar demo')),
        ],
        children: [
          Text(
            'Se cargará un mes sintético (tareas, eventos y registros diarios) en ${session.email}. '
            'Las tareas usan ids "demo-…": repetir la carga las reemplaza sin duplicarlas y no toca tus otros datos. '
            'El perfil y los registros de días existentes no se sobrescriben.',
            style: AppText.body.copyWith(color: context.moody.textSecondary),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final report = await DemoSeeder(remote: remote).seed(uid: uid, email: session.email);
      await controller.sync?.syncNow();
      if (mounted) setState(() => _result = report.summary);
    } catch (error) {
      if (mounted) setState(() => _result = 'No se pudo cargar la demo: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (session.isGuest || session.backend == null || !DemoSeeder.isAllowed(session.email)) {
      return const SizedBox.shrink();
    }
    final moody = context.moody;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: MoodyCard(
        key: const ValueKey('demo-seed'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Cuenta de demostración', style: AppText.cardTitle.copyWith(color: moody.textPrimary)),
            const SizedBox(height: 4),
            Text(
              'Esta cuenta está designada para la demo del trabajo de grado.',
              style: AppText.caption.copyWith(color: moody.textSecondary),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _seed,
                icon: _busy
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.science_rounded, size: 18),
                label: const Text('Cargar datos de demostración'),
              ),
            ),
            if (_result != null) ...[
              const SizedBox(height: 8),
              Text(_result!, style: AppText.caption.copyWith(color: moody.textPrimary)),
            ],
          ],
        ),
      ),
    );
  }
}

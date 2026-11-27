// Cubre: el icono de la nube del encabezado: se ve al sincronizar (subiendo o
// bajando), sigue sin conexión y desaparece después de sincronizar.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/comun/componentes/sin_conexion.dart';
import 'package:moodydo/comun/diseno/tema.dart';
import 'package:moodydo/sincronizacion/sincronizar.dart';

void main() {
  Future<void> show(WidgetTester tester, SyncState state) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(backgroundColor: Colors.black, body: Center(child: OfflineBadge(state: state))),
    ));
    await tester.pump(const Duration(milliseconds: 350));
  }

  Finder icon(IconData data) => find.byIcon(data);

  testWidgets('shows syncing at once and hides after syncing', (tester) async {
    // Al abrir: baja lo nuevo, sin nada por subir.
    await show(tester, const SyncState(phase: SyncPhase.syncing));
    expect(icon(Icons.cloud_sync_rounded), findsOneWidget, reason: 'se ve de inmediato, también al bajar');

    // Un cambio local: se está subiendo.
    await show(tester, const SyncState(phase: SyncPhase.syncing, pending: 1));
    expect(icon(Icons.cloud_upload_rounded), findsOneWidget);

    // Confirmado: la nube lista un momento y se va.
    await show(tester, const SyncState(phase: SyncPhase.synced));
    expect(icon(Icons.cloud_done_rounded), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('offline-badge')), findsNothing);
  });

  testWidgets('stays while offline with pending changes', (tester) async {
    await show(tester, const SyncState(phase: SyncPhase.offline, pending: 2));
    expect(icon(Icons.cloud_off_rounded), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(icon(Icons.cloud_off_rounded), findsOneWidget, reason: 'no se ha subido todavía');
  });
}

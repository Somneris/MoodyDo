import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/widgets/slot_scoring_debug_panel.dart';

void main() {
  testWidgets('shows sample slot scores and lets the priority change', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SlotScoringDebugPanel())),
    );

    expect(find.text('Herramienta temporal de scoring'), findsOneWidget);
    expect(find.text('Prioridad: 2'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('debug-priority-slider')),
      const Offset(180, 0),
    );
    await tester.pump();

    expect(find.text('Prioridad: 3'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Ventanas factibles:'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.textContaining('Ventanas factibles:'), findsOneWidget);
    expect(find.textContaining('Puntuación final:'), findsWidgets);
  });
}

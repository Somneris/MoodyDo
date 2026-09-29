// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:moodydo/main.dart';
import 'package:moodydo/widgets/top_nav_menu.dart';

void main() {
  testWidgets('home renders summary without layout errors', (WidgetTester tester) async {
    await tester.pumpWidget(const MoodyDo());
    await tester.pumpAndSettle();

    expect(find.text('La más importante es:'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final calendarButton = find.descendant(
      of: find.byType(TopNavMenu),
      matching: find.byIcon(Icons.calendar_month_rounded),
    );
    await tester.tap(calendarButton);
    await tester.pumpAndSettle();

    expect(find.text('Calendario'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('text input keeps focus until dismissed', (WidgetTester tester) async {
    await tester.pumpWidget(const MoodyDo());
    await tester.pumpAndSettle();

    final input = find.byType(TextField);
    await tester.tap(input);
    await tester.enterText(input, 'Terminar informe');
    await tester.pump();

    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);

    await tester.tapAt(const Offset(400, 120));
    await tester.pump();
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);

    await tester.tap(input);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);

    await tester.tap(input);
    await tester.tap(find.byIcon(Icons.eco_rounded));
    await tester.pump();
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isFalse);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  });
}

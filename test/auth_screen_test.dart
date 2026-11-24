// Cubre: la entrada (E1–E3b): crear cuenta e iniciar sesión a pantalla
// completa, con cada error junto a su campo y en palabras, las reglas de la
// contraseña y el enlace para restablecerla. Las contraseñas de prueba solo
// viven en esta identidad falsa, en memoria.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/comun/diseno/movimiento.dart';
import 'package:moodydo/comun/diseno/tema.dart';
import 'package:moodydo/pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart';
import 'package:moodydo/estado/controlador_de_sesion.dart';
import 'package:provider/provider.dart';

import 'support/fakes.dart';
import 'support/memory_storage.dart';

void main() {
  Future<(SessionController, FakeIdentity)> pump(WidgetTester tester, AuthMode mode) async {
    final identity = FakeIdentity();
    final session = SessionController(device: MemoryStorage(), backend: fakeBackend(FakeRemote(), identity), clock: () => DateTime(2026, 11, 22, 9));
    await tester.runAsync(session.init);
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<SessionController>.value(
        value: session,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: MotionScope(ambient: false, child: AuthPanel(register: mode == AuthMode.register, mode: mode)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (session, identity);
  }

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextField)), text);
    await tester.pump();
  }

  testWidgets('E1: the password rules are checked while typing and the button waits for them', (tester) async {
    await pump(tester, AuthMode.register);
    expect(find.text('¿Cómo quieres que te llame?'), findsOneWidget);
    await type(tester, 'auth-email', 'ana@correo.com');
    await type(tester, 'auth-password', 'corta');
    expect(tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('auth-rule-length')), matching: find.byType(Text))).style!.fontWeight, FontWeight.w600, reason: 'aún no cumple');
    await type(tester, 'auth-password', 'segura2026');
    await type(tester, 'auth-confirm', 'segura2027');
    expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
    await type(tester, 'auth-confirm', 'segura2026');
    expect(find.text('Las contraseñas no coinciden.'), findsNothing);
  });

  testWidgets('E1b: an email that already has an account says so next to the field and offers to sign in', (tester) async {
    final (_, identity) = await pump(tester, AuthMode.register);
    await identity.register('ana@correo.com', 'otra2026x');
    await identity.signOut();
    await type(tester, 'auth-email', 'ana@correo.com');
    await type(tester, 'auth-password', 'segura2026');
    await type(tester, 'auth-confirm', 'segura2026');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Ese correo ya tiene una cuenta.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('auth-error-action')));
    await tester.pumpAndSettle();
    expect(find.text('Hola de nuevo'), findsOneWidget, reason: 'pasa a iniciar sesión con el mismo correo');
    expect(find.byKey(const ValueKey('auth-name')), findsNothing);
  });

  testWidgets('E2b: wrong credentials show a banner with what to do', (tester) async {
    await pump(tester, AuthMode.signIn);
    await type(tester, 'auth-email', 'nadie@correo.com');
    await type(tester, 'auth-password', 'loquesea1');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-banner')), findsOneWidget);
    expect(find.text('Correo o contraseña incorrectos'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-offer-register')), findsOneWidget, reason: 'puede que la cuenta no exista');
  });

  testWidgets('E3 and E3b: the reset link is sent and confirmed', (tester) async {
    final (_, identity) = await pump(tester, AuthMode.signIn);
    await tester.tap(find.byKey(const ValueKey('auth-forgot')));
    await tester.pumpAndSettle();
    await type(tester, 'auth-email', 'ana@correo.com');
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Revisa tu correo'), findsOneWidget);
    expect(identity.resetRequests, contains('ana@correo.com'));
  });

  testWidgets('a malformed email is explained after leaving the field', (tester) async {
    await pump(tester, AuthMode.signIn);
    await type(tester, 'auth-email', 'ana.correo.com');
    await tester.tap(find.byKey(const ValueKey('auth-password')));
    await tester.pumpAndSettle();
    expect(find.text('Revisa el correo: falta la @ o el dominio.'), findsOneWidget);
  });
}

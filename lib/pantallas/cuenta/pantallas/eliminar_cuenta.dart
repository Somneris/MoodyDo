// Qué hace: 10 · Eliminar la cuenta (C&A10): dice con tus cifras todo lo que se
//   pierde, ofrece cerrar sesión en su lugar y solo borra con la contraseña y
//   «Entiendo».
// Usado por: pantallas/cuenta/pantallas/pantalla_cuenta.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, estado/controlador_de_la_app.dart,
//   estado/controlador_de_sesion.dart,
//   pantallas/cuenta/componentes/estado_de_sincronizacion.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   servicios/vibracion.dart, sincronizacion/contrato_de_la_nube.dart, paquete
//   provider
// Notas: Borra la nube, el dispositivo y el usuario de Firebase; la contraseña va
//   directo a Firebase.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../servicios/vibracion.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../estado/controlador_de_sesion.dart';
import '../../../sincronizacion/contrato_de_la_nube.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/pagina_de_lista.dart' show ListPage;
import '../../entrada/pantallas/bienvenida_e_inicio_de_sesion.dart' show AuthField;
import '../componentes/estado_de_sincronizacion.dart';

/// Abre «Eliminar cuenta» (C&A10).
Future<void> openDeleteAccount(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const DeleteAccountScreen()));

/// C&A10 · Eliminar la cuenta: primero dice, con tus cifras, todo lo que se
/// pierde; ofrece cerrar sesión en su lugar; y solo borra con la contraseña
/// y la casilla «Entiendo». Sin cuenta, borra los datos de este dispositivo.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _password = TextEditingController();
  bool _show = false;
  bool _understood = false;
  bool _busy = false;
  String? _passwordError;

  /// Un error que no es del campo: (título, qué hacer).
  (String, String)? _banner;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  bool get _isGuest => context.read<SessionController>().isGuest;

  /// Con Google se confirma eligiendo la cuenta.
  bool get _google => context.read<SessionController>().usesGoogle;

  bool get _valid => _understood && (_isGuest || _google || _password.text.isNotEmpty) && !_busy;

  Future<void> _delete() async {
    if (!_valid) return;
    final session = context.read<SessionController>();
    final controller = context.read<AppController>();
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _banner = null;
      _passwordError = null;
    });
    try {
      // Antes de volver a la bienvenida se cierran las páginas de encima.
      await session.deleteAccount(password: _password.text, sync: controller.sync, beforeLeaving: () => navigator.popUntil((route) => route.isFirst));
      Haptics.selection();
    } on IdentityException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        switch (error.code) {
          case 'wrong-password' || 'invalid-credential' || 'user-mismatch' || 'user-not-found':
            _passwordError = 'La contraseña no es correcta. Revísala o restablécela al iniciar sesión.';
          case 'too-many-requests':
            _banner = ('Demasiados intentos', 'Espera unos minutos e inténtalo otra vez. No se borró nada.');
          case 'network-request-failed':
            _banner = ('Sin conexión', 'Necesito internet para borrar tus datos de la nube. No se borró nada.');
          default:
            _banner = ('No se pudo eliminar', error.message);
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _banner = ('No se pudo eliminar', 'Algo falló. Tu cuenta sigue activa; inténtalo otra vez.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final controller = context.watch<AppController>();
    final session = context.watch<SessionController>();
    final guest = session.isGuest;
    final activities = controller.tasks.length;
    final streak = controller.streak;
    final achievements = controller.achievements.where((a) => a.unlocked).length;
    final categories = controller.activeCategories.length;
    final routines = controller.profile.routines.length;
    final lost = <(IconData, String, String)>[
      (
        Icons.event_note_rounded,
        activities == 1 ? '1 actividad' : '$activities actividades',
        'Tus tareas, eventos y notas, con lo que hiciste, cuándo y cómo te fue.',
      ),
      (
        Icons.local_fire_department_rounded,
        'Tu progreso',
        'Tu calidad de planificación, tu racha (la mejor: ${streak.bestStreak} ${streak.bestStreak == 1 ? 'día' : 'días'})${achievements > 0 ? ' y $achievements ${achievements == 1 ? 'logro' : 'logros'}' : ''}.',
      ),
      (
        Icons.tune_rounded,
        'Tus preferencias',
        '$categories categorías con su orden, tu sueño, tus franjas${routines > 0 ? ' y $routines ${routines == 1 ? 'rutina' : 'rutinas'}' : ''}.',
      ),
      (
        Icons.psychology_rounded,
        'Lo que Moody aprendió de ti',
        'Tus mejores horas, cuánto tardas y lo que te funciona. Empezaría de cero.',
      ),
      if (!guest)
        (
          Icons.alternate_email_rounded,
          'Tu cuenta',
          '${session.email ?? 'Tu correo'} deja de existir en MoodyDo, en todos tus dispositivos.',
        ),
    ];
    final red = moody.isDark ? const Color(0xFFFF7A7A) : const Color(0xFFD93A3A);
    return ListPage(
      title: guest ? 'Borrar mis datos' : 'Eliminar tu cuenta',
      subtitle: 'No se puede deshacer',
      tone: StageTone.orange,
      backKey: const ValueKey('delete-back'),
      bottom: SafeArea(
        top: false,
        child: Padding(
          padding: context.pad(13, 4, 13, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_banner case (final head, final body))
                Container(
                  key: const ValueKey('delete-banner'),
                  margin: EdgeInsets.only(bottom: context.px(8)),
                  padding: context.pad(11, 9, 11, 9),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(AppColors.amber.withValues(alpha: .12), MoodySurface.card(context)),
                    borderRadius: BorderRadius.circular(context.px(13)),
                    border: Border.all(color: AppColors.amber.withValues(alpha: .55)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(head, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(11))),
                      Text(body, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10.5))),
                    ],
                  ),
                ),
              _DangerButton(
                key: const ValueKey('delete-confirm'),
                label: guest ? 'Borrar mis datos para siempre' : 'Eliminar mi cuenta para siempre',
                color: red,
                loading: _busy,
                onPressed: _valid ? _delete : null,
              ),
              MoodyButton.link(key: const ValueKey('delete-cancel'), label: 'Cancelar', onPressed: _busy ? null : () => Navigator.of(context).maybePop()),
            ],
          ),
        ),
      ),
      children: [
        Padding(
          padding: context.pad(6, 0, 6, 10),
          child: Text(
            guest
                ? 'Se borra todo lo que guardaste en este dispositivo. No hay copia en la nube: no podrás recuperarlo.'
                : 'Se borra todo, en la nube y en este dispositivo. No hay copia ni papelera: no podrás recuperarlo.',
            style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5)),
          ),
        ),
        // Lo que se pierde, con tus cifras.
        Container(
          key: const ValueKey('delete-lost'),
          decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: MoodySurface.shadow(context)),
          padding: context.pad(12, 6, 12, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: context.pad(0, 4, 0, 2),
                child: Text('LO QUE VAS A PERDER', style: AppText.caption.copyWith(color: red, fontWeight: FontWeight.w800, letterSpacing: context.px(.7), fontSize: context.px(9))),
              ),
              for (final (i, (icon, title, line)) in lost.indexed)
                Container(
                  padding: context.pad(0, 8, 0, 8),
                  decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: moody.stroke))),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: context.px(24),
                        height: context.px(24),
                        decoration: BoxDecoration(color: red.withValues(alpha: .12), borderRadius: BorderRadius.circular(context.px(8))),
                        child: Icon(icon, size: context.px(13), color: red),
                      ),
                      SizedBox(width: context.px(10)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(11))),
                            Text(line, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        // La salida que no borra nada.
        if (!guest)
          Container(
            margin: EdgeInsets.only(top: context.px(10)),
            padding: context.pad(12, 10, 8, 10),
            decoration: BoxDecoration(
              color: Color.alphaBlend(AppColors.electricBlue.withValues(alpha: .08), MoodySurface.card(context)),
              borderRadius: BorderRadius.circular(context.px(15)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: context.px(14), color: AppColors.electricBlue),
                SizedBox(width: context.px(8)),
                Expanded(
                  child: Text(
                    '¿Solo quieres un descanso? Cierra sesión: tus datos quedan guardados para cuando vuelvas.',
                    style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: context.px(10)),
                  ),
                ),
                TextButton(
                  key: const ValueKey('delete-sign-out'),
                  onPressed: _busy ? null : () => SyncSection.confirmSignOut(context),
                  child: Text('Cerrar sesión', style: AppText.caption.copyWith(color: AppColors.electricBlue, fontWeight: FontWeight.w800, fontSize: context.px(10))),
                ),
              ],
            ),
          ),
        SizedBox(height: context.px(14)),
        if (!guest && _google)
          Padding(
            padding: context.pad(6, 0, 6, 8),
            child: Text('Entraste con Google: al tocar el botón te pediré elegir tu cuenta para confirmar.', key: const ValueKey('delete-google'), style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(10.5))),
          ),
        if (!guest && !_google) ...[
          AuthField(
            key: const ValueKey('delete-password'),
            label: 'Escribe tu contraseña para confirmar',
            controller: _password,
            obscure: !_show,
            hints: const [AutofillHints.password],
            error: _passwordError,
            suffix: IconButton(
              key: const ValueKey('delete-show'),
              tooltip: _show ? 'Ocultar' : 'Ver',
              onPressed: () => setState(() => _show = !_show),
              icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: context.px(14), color: moody.textMuted),
            ),
            onChanged: () => setState(() => _passwordError = null),
            onSubmit: _delete,
          ),
        ],
        // «Entiendo»: obligatoria para activar el botón.
        InkWell(
          key: const ValueKey('delete-understood'),
          borderRadius: BorderRadius.circular(context.px(10)),
          onTap: _busy ? null : () => setState(() => _understood = !_understood),
          child: Padding(
            padding: context.pad(2, 6, 4, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _understood ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  size: context.px(16),
                  color: _understood ? red : moody.textMuted,
                ),
                SizedBox(width: context.px(8)),
                Expanded(
                  child: Text(
                    'Entiendo que se borra todo y que no se puede recuperar.',
                    style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(10.5)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// El botón rojo: solo aquí, porque es lo único que no se puede deshacer.
class _DangerButton extends StatelessWidget {
  const _DangerButton({super.key, required this.label, required this.color, required this.onPressed, this.loading = false});

  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: enabled || loading ? 1 : .4,
        child: Material(
          color: color,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: context.pad(14, 11, 14, 11),
              child: Center(
                child: loading
                    ? SizedBox(width: context.px(14), height: context.px(14), child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(label, textAlign: TextAlign.center, style: AppText.pill.copyWith(color: Colors.white, fontSize: context.px(11.5))),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

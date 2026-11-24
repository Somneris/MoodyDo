// Qué hace: 0 · Ventanas y hojas con el estilo de Moody.
// Usado por: comun/componentes/hoja_de_actividades.dart,
//   comun/componentes/sesion_con_moody.dart,
//   comun/navegacion/flujo_de_rutinas.dart, comun/navegacion/flujos.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/cuenta/componentes/cargar_demostracion.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, servicios/cerrar_teclado.dart
import 'package:flutter/material.dart';

import '../../servicios/cerrar_teclado.dart';
import '../diseno/escala.dart';
import '../diseno/tema.dart';
import 'botones_y_tarjetas.dart';

/// Abre una hoja inferior con el estilo de MoodyDo, limitada en ancho en
/// pantallas grandes y desplazable con el teclado abierto.
Future<T?> showMoodySheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  dismissKeyboard();
  return showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: isDismissible,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (sheetContext) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
      ),
      child: builder(sheetContext),
    ),
  ),
);
}

/// Panel flotante centrado (no ocupa toda la pantalla): superficie de
/// MoodyDo con un borde de luz tenue, que entra con escala y desvanecimiento.
Future<T?> showMoodyDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  double maxWidth = 520,
}) {
  dismissKeyboard();
  return showGeneralDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  barrierLabel: 'Cerrar',
  barrierColor: context.moody.backgroundDeep.withValues(alpha: 0.72),
  transitionDuration: AppMotion.duration(context, const Duration(milliseconds: 280)),
  pageBuilder: (dialogContext, _, _) => SafeArea(
    child: Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.viewInsetsOf(dialogContext).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.86,
          ),
          child: Material(
            color: dialogContext.moody.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: AppColors.cyan.withValues(alpha: 0.22)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: builder(dialogContext),
            ),
          ),
        ),
      ),
    ),
  ),
  transitionBuilder: (_, animation, _, child) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(curved), child: child),
    );
  },
);
}

/// Estructura común de las hojas: título, cuerpo desplazable y acciones.
class SheetScaffold extends StatelessWidget {
  const SheetScaffold({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.actions = const [],
    this.icon,
    this.headerActions = const [],
    this.verticalActions = false,
  });

  /// Puede ir vacío: entonces solo quedan el subtítulo y los botones.
  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> children;
  final List<Widget> actions;

  /// Botones pequeños junto a la X (por ejemplo, eliminar).
  final List<Widget> headerActions;

  /// Las acciones una debajo de otra, a todo el ancho (la principal arriba).
  final bool verticalActions;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 12, 6),
          child: Row(
            children: [
              if (icon != null) ...[
                IconBubble(icon: icon!, color: AppColors.cyan, size: 38),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title.isNotEmpty) Text(title, style: AppText.sectionTitle.copyWith(color: moody.textPrimary)),
                    if (subtitle != null) ...[
                      if (title.isNotEmpty) const SizedBox(height: 2),
                      Text(subtitle!, style: AppText.caption.copyWith(color: moody.textSecondary)),
                    ],
                  ],
                ),
              ),
              ...headerActions,
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(Icons.close_rounded, color: moody.textSecondary),
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
        if (actions.isNotEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: verticalActions
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, action) in actions.indexed) ...[
                          if (i > 0) const SizedBox(height: 8),
                          action,
                        ],
                      ],
                    )
                  : Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 10,
                      runSpacing: 8,
                      children: actions,
                    ),
            ),
          ),
      ],
    );
  }
}

/// Una pregunta breve en una ventana: lo que pasa y dos salidas.
Future<bool> showMoodyConfirm(BuildContext context, {required String title, required String text, required String confirm, String cancel = 'Cancelar', Key? confirmKey, Key? key, IconData icon = Icons.help_rounded, Color color = AppColors.electricBlue}) async {
  final answer = await showMoodyDialog<bool>(
    context,
    maxWidth: 380,
    builder: (context) {
      final moody = context.moody;
      return SingleChildScrollView(
        key: key,
        padding: context.pad(18, 8, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: context.px(42),
                height: context.px(42),
                decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .15)),
                child: Icon(icon, color: color, size: context.px(22)),
              ),
            ),
            SizedBox(height: context.px(9)),
            Text(title, textAlign: TextAlign.center, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(16))),
            SizedBox(height: context.px(5)),
            Text(text, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11))),
            SizedBox(height: context.px(14)),
            MoodyButton(key: confirmKey, label: confirm, color: color == AppColors.electricBlue ? null : color, onPressed: () => Navigator.pop(context, true)),
            MoodyButton.link(label: cancel, onPressed: () => Navigator.pop(context, false)),
          ],
        ),
      );
    },
  );
  return answer == true;
}

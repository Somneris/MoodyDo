// Qué hace: Marco común de los diálogos y hojas de la app.
// Usado por: screens/flows.dart, screens/shell_screen.dart,
//   screens/streak_screen.dart, screens/welcome_screen.dart,
//   widgets/activity_list_sheet.dart, widgets/completion_dialog.dart,
//   widgets/daily_check_in.dart, widgets/demo_seed_section.dart,
//   widgets/moody_badge.dart, widgets/moody_dialogs.dart,
//   widgets/plan_conversation.dart, widgets/routine_editor.dart,
//   widgets/sync_section.dart, widgets/task_sheets.dart
// Depende de: services/keyboard_guard.dart, theme/app_theme.dart,
//   widgets/ui_kit.dart
import 'package:flutter/material.dart';

import '../services/keyboard_guard.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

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

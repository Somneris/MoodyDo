// Qué hace: 2 · Elegir tarea, evento o nota.
// Usado por: pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart, comun/diseno/escala.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart, servicios/vibracion.dart
import '../../../comun/componentes/botones_y_tarjetas.dart';
import 'package:flutter/material.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';

/// Qué se está creando.
enum EntryKind {
  task('Tarea', Icons.check_circle_outline_rounded, AppColors.leafDeep),
  event('Evento', Icons.event_rounded, AppColors.electricBlue),
  note('Nota', Icons.sticky_note_2_rounded, Color(0xFF8660EE));

  const EntryKind(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;
}

/// Botón del tipo a la izquierda de la barra. Al tocarlo aparece encima una
/// píldora pequeña con tarea, evento y nota.
class TypeToggle extends StatefulWidget {
  const TypeToggle({super.key, required this.kind, required this.onChoose, this.notes = true});

  /// También se puede elegir Nota.
  final bool notes;

  final EntryKind kind;
  final ValueChanged<EntryKind> onChoose;

  @override
  State<TypeToggle> createState() => _TypeToggleState();
}

class _TypeToggleState extends State<TypeToggle> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();

  void _pick(EntryKind kind) {
    _portal.hide();
    widget.onChoose(kind);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final kind = widget.kind;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => CompositedTransformFollower(
          link: _link,
          targetAnchor: Alignment.topLeft,
          followerAnchor: Alignment.bottomLeft,
          offset: const Offset(-4, -10),
          child: Align(
            alignment: Alignment.bottomLeft,
            // Parte del campo: elegir aquí no esconde el teclado.
            child: TextFieldTapRegion(
              child: TapRegion(
              onTapOutside: (_) => _portal.hide(),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                curve: Curves.easeOutBack,
                builder: (context, value, child) => Transform.scale(
                  scale: value,
                  alignment: Alignment.bottomLeft,
                  child: Opacity(opacity: ((value - 0.6) / 0.4).clamp(0.0, 1.0), child: child),
                ),
                child: Material(
                  color: moody.surface,
                  elevation: 6,
                  shadowColor: Colors.black26,
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    key: const ValueKey('type-menu'),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final option in EntryKind.values)
                          if (widget.notes || option != EntryKind.note)
                          Tooltip(
                            message: option.label,
                            child: InkResponse(
                              key: ValueKey('type-${option.name}'),
                              radius: 24,
                              onTap: () => _pick(option),
                              child: AnimatedContainer(
                                duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(color: option == kind ? option.color.withValues(alpha: 0.16) : Colors.transparent, borderRadius: BorderRadius.circular(18)),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(option.icon, color: option.color, size: 22),
                                    const SizedBox(height: 2),
                                    Text(
                                      option.label,
                                      style: AppText.caption.copyWith(color: moody.textPrimary, fontSize: 11, fontWeight: FontWeight.w700),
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
              ),
            ),
            ),
          ),
        ),
        child: Tooltip(
          message: 'Tipo: ${kind.label}',
          child: InkResponse(
            key: const ValueKey('type-toggle'),
            radius: 24,
            onTap: _portal.toggle,
            child: AnimatedContainer(
              duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
              width: context.px(29),
              height: context.px(29),
              // `.tyb`: el color del tipo, con su brillo.
              decoration: BoxDecoration(shape: BoxShape.circle, color: kind.color, boxShadow: [BoxShadow(color: kind.color.withValues(alpha: .7), blurRadius: context.px(12), spreadRadius: -context.px(2))]),
              child: Icon(kind.icon, color: Colors.white, size: context.px(14)),
            ),
          ),
        ),
      ),
    );
  }
}

/// «¿Qué vas a crear?»: tres botones juntos, pegados a la barra, para elegir
/// con el pulgar. Nada viene elegido.
class TypePick extends StatelessWidget {
  const TypePick({super.key, required this.onChoose, this.message, this.category, this.day, this.onlyRoutines = false});

  /// Solo tareas y eventos que se repiten.
  final bool onlyRoutines;

  /// Desde un día: «¿Qué vas a agregar hoy?».
  final String? day;

  /// Desde una categoría: «¿Qué vas a agregar a Estudio?».
  final String? category;

  final ValueChanged<EntryKind> onChoose;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Padding(
      padding: EdgeInsets.only(bottom: context.px(6)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: message != null
                  ? [TextSpan(text: message)]
                  : day != null
                  ? [
                      const TextSpan(text: '¿Qué vas a agregar '),
                      TextSpan(text: day == 'Hoy' || day == 'Mañana' || day == 'Ayer' ? day!.toLowerCase() : 'el ${day!.toLowerCase()}', style: const TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w900)),
                      const TextSpan(text: '?'),
                    ]
                  : category == null
                  ? [TextSpan(text: onlyRoutines ? '¿Qué se repite?' : '¿Qué vas a crear?')]
                  : [
                      const TextSpan(text: '¿Qué vas a agregar a '),
                      TextSpan(text: category, style: TextStyle(color: TaskLabels.categoryColor(category), fontWeight: FontWeight.w900)),
                      const TextSpan(text: '?'),
                    ],
            ),
            key: const ValueKey('type-pick-message'),
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: message == null ? moody.textPrimary : AppColors.flame, fontWeight: FontWeight.w800, fontSize: context.px(11.5)),
          ),
          SizedBox(height: context.px(6)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final kind in EntryKind.values)
                  if (!onlyRoutines || kind != EntryKind.note)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: context.px(3)),
                    child: Material(
                      color: MoodySurface.background(context),
                      elevation: 3,
                      shadowColor: Colors.black26,
                      shape: StadiumBorder(side: BorderSide(color: kind.color.withValues(alpha: .35))),
                      child: InkWell(
                        key: ValueKey('pick-${kind.name}'),
                        customBorder: const StadiumBorder(),
                        onTap: () {
                          Haptics.selection();
                          onChoose(kind);
                        },
                        child: Padding(
                          padding: context.pad(13, 9, 13, 9),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(kind.icon, size: context.px(13), color: kind.color),
                              SizedBox(width: context.px(4)),
                              Text(kind.label, style: AppText.pill.copyWith(color: kind.color, fontSize: context.px(11.5))),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

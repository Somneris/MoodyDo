// Qué hace: 0 · Piezas comunes: tarjetas, botón principal, estados vacíos y
//   etiquetas de las tareas.
// Usado por: comun/componentes/calendario.dart,
//   comun/componentes/hoja_de_actividades.dart,
//   comun/componentes/hojas_y_ventanas.dart,
//   comun/componentes/sesion_con_moody.dart, comun/navegacion/flujos.dart,
//   main.dart, pantallas/agenda/componentes/datos_de_actividad.dart,
//   pantallas/agenda/componentes/fila_de_actividad.dart,
//   pantallas/agenda/componentes/rejilla_del_dia.dart,
//   pantallas/agenda/componentes/tarjeta_de_agenda.dart,
//   pantallas/agenda/componentes/vista_dia.dart,
//   pantallas/agenda/componentes/vista_mes.dart,
//   pantallas/agenda/componentes/vista_semana.dart,
//   pantallas/agenda/pantallas/detalle_de_actividad.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/crear/componentes/selector_de_tipo.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   pantallas/cuenta/componentes/cargar_demostracion.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart,
//   pantallas/cuenta/componentes/editor_de_rutina.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/tutorial.dart,
//   pantallas/listas/componentes/como_vas_en_categoria.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/progreso/componentes/aviso_de_logro.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart,
//   pantallas/progreso/componentes/tarjeta_lo_que_encontre.dart,
//   pantallas/progreso/componentes/ventana_racha_del_dia.dart,
//   pantallas/progreso/pantallas/pagina_de_indicador.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, modelos/actividad.dart,
//   servicios/estilo_de_categorias.dart, servicios/formato_de_hora.dart,
//   servicios/vibracion.dart
import 'package:flutter/material.dart';

import '../../servicios/estilo_de_categorias.dart';

import '../../modelos/actividad.dart';
import '../../servicios/formato_de_hora.dart';
import '../../servicios/vibracion.dart';
import '../diseno/escala.dart';
import '../diseno/superficies.dart';
import '../diseno/tema.dart';

/// Tarjeta base de MoodyDo: simple, con sombra suave y, si es interactiva, un
/// leve hundimiento al presionarla.
class MoodyCard extends StatelessWidget {
  const MoodyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.depth = 4,
    this.color,
    this.onTap,
    this.outlined = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double depth;
  final Color? color;
  final VoidCallback? onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: AppSurfaces.raised(
        context,
        radius: radius,
        depth: depth,
        color: color,
        outlined: outlined,
      ),
      // Material transparente: los controles internos dibujan su respuesta
      // táctil sobre la tarjeta, no debajo de su color.
      child: Material(type: MaterialType.transparency, child: child),
    );
    if (onTap == null) return card;
    return Pressable(
      onTap: onTap!,
      borderRadius: BorderRadius.circular(radius),
      child: card,
    );
  }
}

/// Envuelve un hijo con respuesta de presión: escala sutil y "ripple" sin
/// color de fondo, para mantener el lenguaje plano.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback onTap;
  final BorderRadius borderRadius;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _down ? 0.975 : 1,
        duration: AppMotion.duration(context, const Duration(milliseconds: 120)),
        curve: Curves.easeOut,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: (value) => setState(() => _down = value),
            borderRadius: widget.borderRadius,
            splashColor: AppColors.cyan.withValues(alpha: 0.08),
            highlightColor: Colors.transparent,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Botón principal con relieve: un borde inferior sólido que se hunde al
/// presionarlo. Reservado para la acción más importante de cada pantalla.
class PrimaryButton extends StatefulWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = AppColors.electricBlue,
    this.shade = AppColors.blueShade,
    this.loading = false,
  });

  /// Variante verde, para confirmar y completar.
  const PrimaryButton.green({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
  }) : color = AppColors.leaf,
       shade = AppColors.leafDeep;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;
  final Color shade;
  final bool loading;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  static const _lip = 4.0;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.loading;
    final moody = context.moody;
    final face = enabled ? widget.color : moody.stroke;
    final lip = enabled ? widget.shade : moody.textMuted.withValues(alpha: 0.35);
    final sunk = _down && enabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: () => setState(() => _down = false),
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedContainer(
          duration: AppMotion.duration(context, const Duration(milliseconds: 70)),
          margin: EdgeInsets.only(top: sunk ? _lip : 0),
          padding: EdgeInsets.only(bottom: sunk ? 0 : _lip),
          decoration: BoxDecoration(color: lip, borderRadius: BorderRadius.circular(16)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
            decoration: BoxDecoration(color: face, borderRadius: BorderRadius.circular(16)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.loading)
                  const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                  )
                else ...[
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 19, color: enabled ? Colors.white : moody.textMuted),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      style: AppText.pill.copyWith(
                        color: enabled ? Colors.white : moody.textMuted,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Los botones del artifact.
enum MoodyButtonKind {
  /// `.primary`: la acción principal; oscuro en claro y blanco en oscuro.
  primary,

  /// `.secondary`: una salida más; la superficie de las tarjetas.
  secondary,

  /// `.secondary.rec`: la salida recomendada, con borde verde.
  recommended,

  /// `.link`: texto pequeño, sin fondo.
  link,
}

/// Un botón a todo el ancho, en forma de píldora, con las medidas del
/// artifact. Con [glow] brilla del color de la luz de la pantalla.
class MoodyButton extends StatelessWidget {
  const MoodyButton({super.key, required this.label, required this.onPressed, this.kind = MoodyButtonKind.primary, this.icon, this.loading = false});

  const MoodyButton.secondary({super.key, required this.label, required this.onPressed, this.icon, this.loading = false}) : kind = MoodyButtonKind.secondary;

  const MoodyButton.recommended({super.key, required this.label, required this.onPressed, this.icon, this.loading = false}) : kind = MoodyButtonKind.recommended;

  const MoodyButton.link({super.key, required this.label, required this.onPressed, this.icon}) : kind = MoodyButtonKind.link, loading = false;

  final String label;
  final VoidCallback? onPressed;
  final MoodyButtonKind kind;
  final IconData? icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final enabled = onPressed != null && !loading;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF0B9A64);
    if (kind == MoodyButtonKind.link) {
      return Center(
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(foregroundColor: moody.textSecondary, padding: context.pad(10, 6, 10, 6)),
          child: Text(label, textAlign: TextAlign.center, style: AppText.pill.copyWith(fontSize: context.px(11), color: moody.textSecondary)),
        ),
      );
    }
    final (Color fill, Color ink) = switch (kind) {
      MoodyButtonKind.primary => (moody.isDark ? const Color(0xFF17694D) : const Color(0xFF1C8F66), Colors.white),
      MoodyButtonKind.recommended => (Color.alphaBlend(AppColors.leaf.withValues(alpha: .14), MoodySurface.card(context)), moody.textPrimary),
      _ => (MoodySurface.card(context), moody.textPrimary),
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
      side: kind == MoodyButtonKind.recommended ? BorderSide(color: green, width: 1.5) : BorderSide.none,
    );
    return Opacity(
      opacity: enabled ? 1 : .4,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          shadows: kind == MoodyButtonKind.primary ? null : MoodySurface.shadow(context),
        ),
        child: Material(
          color: fill,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: enabled
                ? () {
                    Haptics.selection();
                    onPressed!();
                  }
                : null,
            child: Padding(
              padding: context.pad(14, 11, 14, 11),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading)
                    SizedBox.square(dimension: context.px(13), child: CircularProgressIndicator(strokeWidth: 2, color: ink))
                  else ...[
                    if (icon != null) ...[Icon(icon, size: context.px(13), color: ink), SizedBox(width: context.px(6))],
                    Flexible(
                      child: Text(label, textAlign: TextAlign.center, style: AppText.pill.copyWith(color: ink, fontSize: context.px(DesignSizes.button), fontWeight: FontWeight.w800)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Icono dentro de un círculo tonal.
class IconBubble extends StatelessWidget {
  const IconBubble({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
    this.solid = false,
  });

  final IconData icon;
  final Color color;
  final double size;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: solid ? color : color.withValues(alpha: 0.18),
      ),
      child: Icon(icon, size: size * 0.5, color: solid ? Colors.white : color),
    );
  }
}

/// Etiquetas e iconos compartidos para los enums del modelo.
class TaskLabels {
  TaskLabels._();

  /// Reloj de la app, para que "Hoy" y "Mañana" coincidan con el de pruebas.
  static DateTime Function() clock = DateTime.now;

  static String priority(int? importance) => switch (importance) {
    3 => 'Alta',
    2 => 'Media',
    1 => 'Baja',
    _ => 'Sin prioridad',
  };

  static String mood(Mood mood) => switch (mood) {
    Mood.happy => 'Feliz',
    Mood.neutral => 'Meh',
    Mood.stressed => 'Molesto',
    Mood.fun => 'Divertido',
    Mood.tired => 'Cansado',
  };

  static IconData moodIcon(Mood? mood) => switch (mood) {
    Mood.happy => Icons.sentiment_satisfied_alt_rounded,
    Mood.fun => Icons.sentiment_very_satisfied_rounded,
    Mood.neutral || null => Icons.sentiment_neutral_rounded,
    Mood.tired => Icons.sentiment_dissatisfied_rounded,
    Mood.stressed => Icons.sentiment_very_dissatisfied_rounded,
  };

  static Color moodColor(Mood? mood) => switch (mood) {
    Mood.happy || Mood.fun => AppColors.leaf,
    Mood.neutral || null => AppColors.moodNeutral,
    Mood.tired => AppColors.amber,
    Mood.stressed => AppColors.red,
  };

  static String feedback(TaskEnergyFeedback feedback) => switch (feedback) {
    TaskEnergyFeedback.good => 'Bien',
    TaskEnergyFeedback.normal => 'Normal',
    TaskEnergyFeedback.tired => 'Cansado',
    TaskEnergyFeedback.bad => 'Mal',
  };

  static IconData feedbackIcon(TaskEnergyFeedback feedback) => switch (feedback) {
    TaskEnergyFeedback.good => Icons.sentiment_very_satisfied_rounded,
    TaskEnergyFeedback.normal => Icons.sentiment_satisfied_rounded,
    TaskEnergyFeedback.tired => Icons.sentiment_dissatisfied_rounded,
    TaskEnergyFeedback.bad => Icons.sentiment_very_dissatisfied_rounded,
  };

  static Color categoryColor(String? category) {
    final key = category?.trim().toLowerCase() ?? '';
    if (key.isEmpty) return AppColors.moodNeutral;
    return CategoryStyle.colorOf(category);
  }

  static IconData categoryIcon(String? category) => CategoryStyle.iconOf(category);

  static String time(DateTime value) => TimeFormat.clock(value);

  static const weekdaysShort = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  static const months = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio',
    'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];

  static String day(DateTime value, {DateTime? today}) {
    final now = today ?? clock();
    final d = DateTime(value.year, value.month, value.day);
    final t = DateTime(now.year, now.month, now.day);
    final diff = d.difference(t).inDays;
    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Mañana';
    if (diff == -1) return 'Ayer';
    return '${weekdaysShort[value.weekday - 1]} ${value.day} ${months[value.month - 1].substring(0, 3)}';
  }

  static String range(Task task) {
    final start = task.scheduledStart;
    if (start == null) return 'Sin hora';
    return '${time(start)} – ${time(task.scheduledEnd!)}';
  }

  /// Cuándo es, en pocas palabras: «Hoy 9:00», «Mañana, sin hora», «Sin fecha».
  static String when(Task task) {
    final date = task.scheduledDate ?? task.scheduledStart;
    if (date == null) return task.deadline == null ? 'Sin fecha' : 'Antes del ${day(task.deadline!).toLowerCase()}';
    final start = task.scheduledStart;
    return start == null || task.allDay ? '${day(date)}, sin hora' : '${day(date)} ${time(start)}';
  }
}

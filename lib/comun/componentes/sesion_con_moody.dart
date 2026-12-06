// Qué hace: 0 · Sesión con Moody (VS2, VS3): pantalla completa con ‹, la esfera y ✕
//   («¿Salir? Sí»), la pregunta grande, las opciones y la actividad al fondo.
// Usado por: comun/navegacion/flujo_de_rutinas.dart, comun/navegacion/flujos.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/completar/pantallas/preguntas_de_moody.dart,
//   pantallas/energia/pantallas/poca_energia.dart,
//   pantallas/moody/pantallas/pantalla_moody.dart,
//   pantallas/planificar/componentes/piezas_de_la_conversacion.dart,
//   pantallas/planificar/pantallas/conversacion.dart,
//   pantallas/planificar/pantallas/espacio_libre.dart,
//   pantallas/planificar/pantallas/ver_por_que.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart
// Depende de: comun/componentes/boton_con_relieve.dart,
//   comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/cambio_rodante.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/hojas_y_ventanas.dart, comun/componentes/medir_alto.dart,
//   comun/diseno/escala.dart, comun/diseno/luz_de_fondo.dart,
//   comun/diseno/movimiento.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, comun/navegacion/abrir_sesion_con_moody.dart,
//   modelos/actividad.dart, pantallas/crear/componentes/campos_y_selectores.dart,
//   servicios/formato_de_hora.dart, servicios/sonidos.dart,
//   servicios/vibracion.dart
// Notas: También las preguntas de un toque a pantalla completa
//   (showSessionQuestion).
import '../diseno/movimiento.dart' show MotionScope;
import 'boton_con_relieve.dart';
import 'dart:async';

import '../../servicios/sonidos.dart';
import 'package:flutter/material.dart';
import '../navegacion/abrir_sesion_con_moody.dart';

import '../../modelos/actividad.dart';
import '../../servicios/vibracion.dart';
import '../../servicios/formato_de_hora.dart';
import '../diseno/tema.dart';
import '../diseno/luz_de_fondo.dart';
import 'esfera_moody.dart';
import '../../pantallas/crear/componentes/campos_y_selectores.dart' show formatDuration;
import 'botones_y_tarjetas.dart';
import 'cambio_rodante.dart';
import 'hojas_y_ventanas.dart';
import 'medir_alto.dart';
import '../diseno/escala.dart';
import '../diseno/superficies.dart';

class SessionScaffold extends StatefulWidget {
  const SessionScaffold({
    super.key,
    required this.message,
    required this.body,
    this.eyebrow,
    this.detail,
    this.orb = OrbMood.ask,
    this.tone = StageTone.blue,
    this.onBack,
    this.work,
    this.howTo,
    this.messageKey,
    this.confirmClose = true,
    this.leaveTitle = '¿Seguro que quieres salir?',
    this.leaveText = 'Si sales, pierdes esta conversación.',
    this.actions = const [],
    this.band = DesignSizes.sessionBand,
  });

  /// Lo que se trabaja, en pequeño y mayúsculas sobre la pregunta.
  final String? eyebrow;

  /// La pregunta o la frase de Moody, en grande y blanca.
  final String message;
  final Key? messageKey;

  /// Una línea pequeña bajo la pregunta.
  final String? detail;

  /// «¿Cómo decido?», pequeño bajo la pregunta.
  final VoidCallback? howTo;

  final Widget body;
  final OrbMood orb;
  final StageTone tone;
  final VoidCallback? onBack;

  /// La actividad al fondo.
  final Task? work;

  /// Pedir «¿Salir? Sí» antes de cerrar.
  final bool confirmClose;
  final String leaveTitle;
  final String leaveText;

  /// Los botones de abajo, cerca del pulgar (`.cta` de la propuesta de diseño).
  final List<Widget> actions;

  /// Qué fracción del alto ocupa la franja de color (`--bh`).
  final double band;

  @override
  State<SessionScaffold> createState() => _SessionScaffoldState();
}

class _SessionScaffoldState extends State<SessionScaffold> {
  /// Lo que mide el encabezado, para que la luz llegue hasta su último texto.
  double? _head;

  @override
  void initState() {
    super.initState();
    menuGuards.add(_mayLeave);
  }

  @override
  void dispose() {
    menuGuards.remove(_mayLeave);
    super.dispose();
  }

  /// El menú también sale; si la sesión pide confirmar, primero pregunta.
  bool _mayLeave() {
    if (!mounted || !widget.confirmClose || !(ModalRoute.of(context)?.isCurrent ?? true)) return true;
    _close();
    return false;
  }

  Future<void> _close() async {
    if (widget.confirmClose) {
      Haptics.selection();
      unawaited(Sounds.play(AppSound.notice));
      final leave = await showMoodyConfirm(
        context,
        key: const ValueKey('session-leave'),
        confirmKey: const ValueKey('session-exit'),
        title: widget.leaveTitle,
        text: widget.leaveText,
        confirm: 'Salir',
        cancel: 'Seguir aquí',
        icon: Icons.logout_rounded,
        color: AppColors.amber,
      );
      if (!leave || !mounted) return;
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  /// Un botón redondo de cristal de la barra de arriba (‹ y ✕).
  Widget _glass(BuildContext context, {required Key key, required String tooltip, required IconData icon, required VoidCallback onTap}) {
    final size = context.px(28);
    return Tooltip(
      message: tooltip,
      child: Material(
        key: key,
        color: Colors.white.withValues(alpha: context.moody.isDark ? .10 : .22),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, color: Colors.white, size: context.px(16)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final side = context.px(64);
    return ButtonTone(
      color: widget.tone.colorFor(moody.isDark),
      child: Scaffold(
      backgroundColor: moody.background,
      body: LightStage(
        tone: widget.tone,
        band: widget.band,
        cover: _head == null ? null : _head! + MediaQuery.paddingOf(context).top,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  // Lo que va en blanco sobre el color (‹, la esfera, la pregunta)
                  // queda fijo; solo se desplaza lo de abajo.
                  MeasureHeight(
                    onChanged: (height) {
                      if (mounted && height != _head) setState(() => _head = height);
                    },
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .56),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                  // `.stop`: ‹, la esfera y ✕.
                  Padding(
                    padding: context.pad(14, 6, 14, 0),
                    child: Row(
                      children: [
                        SizedBox(
                          width: side,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: widget.onBack == null ? null : _glass(context, key: const ValueKey('conv-back'), tooltip: 'Atrás', icon: Icons.chevron_left_rounded, onTap: widget.onBack!),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: Hero(
                              tag: moodyOrbTag,
                              child: MoodyOrb(mood: widget.orb, size: context.px(52), onBand: !moody.isDark),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: side,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _glass(context, key: const ValueKey('session-close'), tooltip: 'Cerrar', icon: Icons.close_rounded, onTap: _close),
                          ),
                        ),
                      ],
                    ),
                  ),
                          Flexible(
                            child: SingleChildScrollView(
                              child: Padding(
                            padding: context.pad(20, 12, 20, 4),
                            child: Column(
                              children: [
                                if (widget.eyebrow != null && widget.eyebrow!.trim().isNotEmpty)
                                  Text(
                                    widget.eyebrow!.toUpperCase(),
                                    maxLines: 3,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.caption.copyWith(
                                      color: Colors.white.withValues(alpha: .82),
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: context.px(.76),
                                      fontSize: context.px(DesignSizes.questionEyebrow) * (widget.eyebrow!.length > 44 ? .86 : 1),
                                    ),
                                  ),
                                SizedBox(height: context.px(6)),
                                RollingSwitcher(
                                  child: Text.rich(
                                    boldSpan(widget.message, AppText.headline.copyWith(color: Colors.white, fontSize: context.px(DesignSizes.question), height: 1.24, fontWeight: FontWeight.w700), underline: true),
                                    key: widget.messageKey ?? ValueKey('session-message-${widget.message}'),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                if (widget.detail != null)
                                  Padding(
                                    padding: EdgeInsets.only(top: context.px(6)),
                                    child: Text.rich(
                                      boldSpan(widget.detail!, AppText.caption.copyWith(color: Colors.white.withValues(alpha: .92), fontSize: context.px(DesignSizes.questionDetail), height: 1.35)),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                if (widget.howTo != null)
                                  GestureDetector(
                                    key: const ValueKey('how-decide'),
                                    onTap: widget.howTo,
                                    child: Padding(
                                      padding: EdgeInsets.only(top: context.px(5)),
                                      child: Text(
                                        '¿Cómo decido?',
                                        style: AppText.caption.copyWith(
                                          color: Colors.white.withValues(alpha: .78),
                                          fontSize: context.px(9.5),
                                          fontWeight: FontWeight.w700,
                                          decoration: TextDecoration.underline,
                                          decorationColor: Colors.white.withValues(alpha: .6),
                                        ),
                                      ),
                                    ),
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
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: context.pad(DesignSizes.sideMargin, 12, DesignSizes.sideMargin, 10),
                          sliver: SliverToBoxAdapter(child: widget.body),
                        ),
                        // Los botones, abajo, cerca del pulgar; si no caben, se
                        // desplazan con lo demás.
                        if (widget.actions.isNotEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Padding(
                              padding: context.pad(DesignSizes.sideMargin, 4, DesignSizes.sideMargin, 4),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final (i, action) in widget.actions.indexed) ...[if (i > 0) SizedBox(height: context.px(7)), action],
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.work != null) WorkCard(task: widget.work!),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// La actividad que se trabaja: el título y, en la misma línea, la hora y los
/// tres iconos pequeños (categoría, importancia y satisfacción).
class WorkCard extends StatelessWidget {
  const WorkCard({super.key, required this.task});

  final Task task;

  String _when() {
    final start = task.scheduledStart;
    final date = task.scheduledDate;
    final duration = task.hasKnownDuration ? formatDuration(task.durationMinutes!) : null;
    final day = date == null ? 'Sin día' : TaskLabels.day(date);
    final time = start == null || task.allDay ? (date == null ? '' : ' · sin hora') : ' ${TimeFormat.clock(start)}';
    return '$day$time${duration == null ? '' : ' · $duration'}';
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final kindColor = task.isEvent ? AppColors.electricBlue : AppColors.leafDeep;
    return Container(
      key: const ValueKey('session-work'),
      margin: context.pad(11, 6, 11, 0),
      padding: context.pad(10, 8, 10, 8),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: MoodySurface.shadow(context)),
      child: Row(
        children: [
          Container(
            width: context.px(24),
            height: context.px(24),
            decoration: BoxDecoration(shape: BoxShape.circle, color: kindColor.withValues(alpha: .16)),
            child: Icon(task.isEvent ? Icons.calendar_today_rounded : Icons.check_rounded, size: context.px(12), color: kindColor),
          ),
          SizedBox(width: context.px(8)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Shimmer(
                  child: Text(
                    task.id == null ? 'Creando' : 'Modificando',
                    key: const ValueKey('work-state'),
                    style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, letterSpacing: context.px(.3), fontSize: context.px(8)),
                  ),
                ),
                Text(
                  task.title.isEmpty ? 'Nueva actividad' : task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(11.5)),
                ),
                SizedBox(height: context.px(1)),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _when(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5)),
                      ),
                    ),
                    SizedBox(width: context.px(4)),
                    TaskMiniIcons(task: task),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Una luz que cruza despacio el texto.
class _Shimmer extends StatefulWidget {
  const _Shimmer({required this.child});

  final Widget child;

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer> with SingleTickerProviderStateMixin {
  late final _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context)) {
      if (!_move.isAnimating) _move.repeat();
    } else {
      _move.stop();
    }
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.moody.textMuted;
    final light = context.moody.isDark ? Colors.white : AppColors.electricBlue;
    return AnimatedBuilder(
      animation: _move,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) {
          final x = -1.6 + 3.2 * _move.value;
          return LinearGradient(begin: Alignment(x - .6, 0), end: Alignment(x + .6, 0), colors: [base, light, base]).createShader(rect);
        },
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Los tres iconos pequeños: categoría, importancia y satisfacción.
class TaskMiniIcons extends StatelessWidget {
  const TaskMiniIcons({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _MiniIcon(icon: Icons.sell_rounded, color: TaskLabels.categoryColor(task.category), on: task.category != null),
      _MiniIcon(icon: Icons.flag_rounded, color: AppColors.priority(task.importance ?? 2), on: task.importance != null),
      _MiniIcon(icon: Icons.sentiment_satisfied_rounded, color: AppColors.leaf, on: task.satisfaction != null),
    ],
  );
}

class _MiniIcon extends StatelessWidget {
  const _MiniIcon({required this.icon, required this.color, required this.on});

  final IconData icon;
  final Color color;
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: context.px(17),
    height: context.px(17),
    margin: EdgeInsets.only(left: context.px(3)),
    decoration: BoxDecoration(shape: BoxShape.circle, color: (on ? color : context.moody.textMuted).withValues(alpha: .16)),
    child: Icon(icon, size: context.px(10), color: on ? color : context.moody.textMuted),
  );
}

/// Una opción de una pregunta de Moody.
class SessionOption<T> {
  const SessionOption(this.key, this.label, this.value, {this.detail, this.icon, this.recommended = false, this.button, this.note});

  /// Como botón de abajo (P1, «Ahora no») en lugar de opción.
  final MoodyButtonKind? button;

  /// Una línea pequeña con la razón.
  final String? note;

  final String key;
  final String label;
  final T? value;
  final String? detail;
  final IconData? icon;
  final bool recommended;
}

/// Una pregunta de Moody como sesión a pantalla completa: la pregunta sobre la
/// franja y las opciones apiladas, cerca del pulgar. Devuelve el valor de la
/// opción elegida (o `null` si se cierra).
Future<T?> showSessionQuestion<T>(
  BuildContext context, {
  required String message,
  required List<SessionOption<T>> options,
  String? eyebrow,
  String? detail,
  OrbMood orb = OrbMood.ask,
  StageTone tone = StageTone.blue,
  Task? work,
  Widget? footer,
}) => openMoodySession<T>(
  context,
  (context) => SessionScaffold(
      eyebrow: eyebrow,
      message: message,
      detail: detail,
      orb: orb,
      tone: tone,
      confirmClose: false,
      work: work,
      actions: [
        for (final option in options)
          if (option.button case final kind?) MoodyButton(key: ValueKey(option.key), label: option.label, kind: kind, onPressed: () => Navigator.pop(context, option.value)),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in options)
            if (option.button == null) _OptionCard<T>(option: option),
          ?footer,
        ],
      ),
    ),
);

class _OptionCard<T> extends StatelessWidget {
  const _OptionCard({required this.option});

  final SessionOption<T> option;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: context.px(DesignSizes.optionGap)),
    child: MoodyOption(key: ValueKey(option.key), label: option.label, detail: option.detail, icon: option.icon, recommended: option.recommended, note: option.note, onTap: () => Navigator.pop(context, option.value)),
  );
}

/// Una opción de una pregunta de Moody (`.choices > div` de la propuesta de diseño): el
/// nombre a la izquierda y el detalle pequeño a la derecha. La recomendada
/// lleva borde verde, luz y «Te recomiendo esta».
class MoodyOption extends StatelessWidget {
  const MoodyOption({super.key, required this.label, this.detail, this.icon, this.recommended = false, this.onTap, this.footer, this.note, this.selected = false});

  /// Marcada: falta confirmarla abajo.
  final bool selected;

  /// La razón, en pequeño bajo el nombre.
  final String? note;

  final String label;
  final String? detail;
  final IconData? icon;
  final bool recommended;
  final VoidCallback? onTap;

  /// Algo más bajo la línea (por ejemplo, «Ver por qué»).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final radius = BorderRadius.circular(context.px(DesignSizes.optionRadius));
    final base = MoodySurface.card(context);
    final rec = recommended;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: rec
            ? [BoxShadow(color: AppColors.leaf.withValues(alpha: .40), blurRadius: context.px(22), spreadRadius: -context.px(12), offset: Offset(0, context.px(8)))]
            : MoodySurface.shadow(context),
      ),
      child: Material(
        color: rec ? Color.alphaBlend(AppColors.leaf.withValues(alpha: .12), base) : base,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected ? BorderSide(color: green, width: 2.5) : rec ? BorderSide(color: green.withValues(alpha: .7), width: 1.5) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap == null
              ? null
              : () {
                  Haptics.selection();
                  onTap!();
                },
          child: Padding(
            padding: context.pad(12, 8, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (icon != null) ...[Icon(icon, size: context.px(14), color: rec ? green : moody.textSecondary), SizedBox(width: context.px(8))],
                    if (detail == null)
                      Expanded(
                        child: Text(
                          label,
                          style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(DesignSizes.option)),
                        ),
                      )
                    else ...[
                      // `.opt`: el nombre a la izquierda y el dato a la derecha.
                      Expanded(
                        child: Text(
                          label,
                          style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(DesignSizes.option)),
                        ),
                      ),
                      SizedBox(width: context.px(8)),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: context.px(132)),
                        child: Text.rich(
                          boldSpan(detail!, AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w600, fontSize: context.px(DesignSizes.optionDetail)), color: moody.textPrimary),
                          maxLines: 2,
                          textAlign: TextAlign.right,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
                if (note != null)
                  Padding(
                    padding: EdgeInsets.only(top: context.px(3)),
                    child: Text(note!, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(9.5))),
                  ),
                if (rec)
                  Padding(
                    padding: EdgeInsets.only(top: context.px(3)),
                    child: Row(
                      children: [
                        Icon(Icons.eco_rounded, size: context.px(10), color: green),
                        SizedBox(width: context.px(3)),
                        Text(
                          'Te recomiendo esta',
                          style: AppText.caption.copyWith(color: green, fontWeight: FontWeight.w800, fontSize: context.px(10)),
                        ),
                      ],
                    ),
                  ),
                ?footer,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

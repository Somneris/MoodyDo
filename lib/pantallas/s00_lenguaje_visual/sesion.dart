// Qué hace: 0 · Sesión con Moody (VS2, VS3): pantalla completa con ‹, la esfera y ✕
//   («¿Salir? Sí»), la pregunta grande, las opciones y la actividad al fondo.
// Usado por: pantallas/flujos.dart, pantallas/s03_planificar/conversacion.dart,
//   pantallas/s06_marcar/preguntas.dart
// Depende de: models/task.dart, pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/esfera.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s02_escribir/campos.dart,
//   services/haptics.dart, services/time_format.dart
// Notas: También las preguntas de un toque a pantalla completa
//   (showSessionQuestion).
import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../services/haptics.dart';
import '../../services/time_format.dart';
import 'tema.dart';
import 'luz.dart';
import 'esfera.dart';
import '../s02_escribir/campos.dart' show formatDuration;
import 'componentes.dart';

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

  @override
  State<SessionScaffold> createState() => _SessionScaffoldState();
}

class _SessionScaffoldState extends State<SessionScaffold> {
  bool _confirming = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _close() {
    if (!widget.confirmClose || _confirming) {
      Navigator.of(context).maybePop();
      return;
    }
    Haptics.selection();
    setState(() => _confirming = true);
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _confirming = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 240));
    return Scaffold(
      backgroundColor: moody.background,
      body: LightStage(
        tone: widget.tone,
        band: .38,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 96,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: widget.onBack == null
                                ? null
                                : IconButton(
                                    key: const ValueKey('conv-back'),
                                    tooltip: 'Atrás',
                                    onPressed: widget.onBack,
                                    icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 30),
                                  ),
                          ),
                        ),
                        Expanded(child: Center(child: MoodyOrb(mood: widget.orb, size: 58, onBand: !moody.isDark))),
                        SizedBox(
                          width: 96,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: AnimatedSwitcher(
                              duration: duration,
                              child: _confirming
                                  ? Material(
                                      key: const ValueKey('session-exit'),
                                      color: Colors.white,
                                      shape: const StadiumBorder(),
                                      child: InkWell(
                                        customBorder: const StadiumBorder(),
                                        onTap: _close,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                          child: Text('¿Salir? Sí', style: AppText.pill.copyWith(color: const Color(0xFFC42B2B), fontSize: 13)),
                                        ),
                                      ),
                                    )
                                  : IconButton(
                                      key: const ValueKey('session-close'),
                                      tooltip: 'Cerrar',
                                      onPressed: _close,
                                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 6),
                    child: Column(
                      children: [
                        if (widget.eyebrow != null && widget.eyebrow!.trim().isNotEmpty)
                          Text(
                            widget.eyebrow!.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .8), fontWeight: FontWeight.w800, letterSpacing: 1.1, fontSize: 11),
                          ),
                        const SizedBox(height: 4),
                        AnimatedSwitcher(
                          duration: duration,
                          child: Text(
                            widget.message,
                            key: widget.messageKey ?? ValueKey('session-message-${widget.message}'),
                            textAlign: TextAlign.center,
                            style: AppText.headline.copyWith(color: Colors.white, fontSize: 21, height: 1.24, fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (widget.detail != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(widget.detail!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .85), fontSize: 13)),
                          ),
                        if (widget.howTo != null)
                          GestureDetector(
                            key: const ValueKey('how-decide'),
                            onTap: widget.howTo,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                '¿Cómo decido?',
                                style: AppText.caption.copyWith(
                                  color: Colors.white.withValues(alpha: .78),
                                  fontSize: 11.5,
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
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: widget.body,
                    ),
                  ),
                  if (widget.work != null) WorkCard(task: widget.work!),
                  const SizedBox(height: 10),
                ],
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
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
      decoration: BoxDecoration(
        color: moody.isDark ? const Color(0xFF10141C) : const Color(0xFFECEFF4),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: moody.stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(shape: BoxShape.circle, color: kindColor.withValues(alpha: .16)),
            child: Icon(task.isEvent ? Icons.calendar_today_rounded : Icons.check_rounded, size: 16, color: kindColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title.isEmpty ? 'Nueva actividad' : task.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: 14)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(child: Text(_when(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 12))),
                    const SizedBox(width: 6),
                    _MiniIcon(icon: Icons.sell_rounded, color: TaskLabels.categoryColor(task.category), on: task.category != null),
                    _MiniIcon(icon: Icons.flag_rounded, color: AppColors.priority(task.importance ?? 2), on: task.importance != null),
                    _MiniIcon(icon: Icons.sentiment_satisfied_rounded, color: AppColors.leaf, on: task.satisfaction != null),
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

class _MiniIcon extends StatelessWidget {
  const _MiniIcon({required this.icon, required this.color, required this.on});

  final IconData icon;
  final Color color;
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 18,
    height: 18,
    margin: const EdgeInsets.only(left: 3),
    decoration: BoxDecoration(shape: BoxShape.circle, color: (on ? color : context.moody.textMuted).withValues(alpha: .16)),
    child: Icon(icon, size: 11, color: on ? color : context.moody.textMuted),
  );
}

/// Una opción de una pregunta de Moody.
class SessionOption<T> {
  const SessionOption(this.key, this.label, this.value, {this.detail, this.icon, this.recommended = false});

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
}) => Navigator.of(context).push<T>(
  MaterialPageRoute<T>(
    fullscreenDialog: true,
    builder: (context) => SessionScaffold(
      eyebrow: eyebrow,
      message: message,
      detail: detail,
      orb: orb,
      tone: tone,
      confirmClose: false,
      work: work,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in options) _OptionCard<T>(option: option),
          ?footer,
        ],
      ),
    ),
  ),
);

class _OptionCard<T> extends StatelessWidget {
  const _OptionCard({required this.option});

  final SessionOption<T> option;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final base = moody.isDark ? const Color(0xFF10141C) : const Color(0xFFECEFF4);
    final rec = option.recommended;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: rec ? [BoxShadow(color: AppColors.leaf.withValues(alpha: .35), blurRadius: 22, spreadRadius: -6, offset: const Offset(0, 8))] : null,
        ),
        child: Material(
          color: rec ? Color.alphaBlend(AppColors.leaf.withValues(alpha: .12), base) : base,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: rec ? AppColors.leafDeep.withValues(alpha: .7) : moody.stroke, width: rec ? 1.5 : 1),
          ),
          child: InkWell(
            key: ValueKey(option.key),
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              Haptics.selection();
              Navigator.pop(context, option.value);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (option.icon != null) ...[Icon(option.icon, size: 19, color: rec ? AppColors.leafDeep : moody.textSecondary), const SizedBox(width: 10)],
                      Expanded(child: Text(option.label, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: 15))),
                      if (option.detail != null)
                        Flexible(
                          child: Text(option.detail!, textAlign: TextAlign.right, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                  if (rec)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text.rich(TextSpan(children: [const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.eco_rounded, size: 14, color: AppColors.leafDeep))), const TextSpan(text: 'Te recomiendo esta')]), style: AppText.caption.copyWith(color: AppColors.leafDeep, fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Qué hace: 6 · Poca energía: EN1 (cada actividad de hoy con «Hazla hoy» o a dónde
//   moverla, y su razón) y EN2 (confirmar).
// Usado por: comun/navegacion/flujos.dart
// Depende de: algoritmo/reglas_por_pilares.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/sesion_con_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, comun/navegacion/abrir_sesion_con_moody.dart,
//   modelos/actividad.dart, servicios/formato_de_hora.dart
// Notas: Nada se mueve sin confirmar.
import 'package:flutter/material.dart';

import '../../../algoritmo/reglas_por_pilares.dart';
import '../../../modelos/actividad.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/navegacion/abrir_sesion_con_moody.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/componentes/sesion_con_moody.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';

/// Lo que eligió la persona en EN1 y EN2.
sealed class EnergyPlanChoice {
  const EnergyPlanChoice();
}

/// EN2 confirmado: mover las sugeridas.
class MoveSuggested extends EnergyPlanChoice {
  const MoveSuggested(this.moves);

  final List<EnergyDecision> moves;
}

/// «Elegir yo»: planificar esta a mano.
class ChooseMyself extends EnergyPlanChoice {
  const ChooseMyself(this.task);

  final Task task;
}

/// EN1 · «Esto es lo que te recomiendo»: cada actividad de hoy con «Hazla
/// hoy» o a dónde moverla, y la razón (la regla y las notas, nunca el título).
/// Nada se mueve sin confirmar en EN2.
Future<EnergyPlanChoice?> showLowEnergyPlan(BuildContext context, {required List<EnergyDecision> decisions, required double energy, int? minutesToBed}) =>
    openMoodySession<EnergyPlanChoice>(context, (_) => _LowEnergyPlan(decisions: decisions, energy: energy, minutesToBed: minutesToBed));

class _LowEnergyPlan extends StatefulWidget {
  const _LowEnergyPlan({required this.decisions, required this.energy, this.minutesToBed});

  final List<EnergyDecision> decisions;
  final double energy;
  final int? minutesToBed;

  @override
  State<_LowEnergyPlan> createState() => _LowEnergyPlanState();
}

class _LowEnergyPlanState extends State<_LowEnergyPlan> {
  /// EN2: confirmar los cambios.
  bool _confirming = false;

  List<EnergyDecision> get _moves => widget.decisions.where((d) => !d.today).toList();

  String _when(DateTime at) => '${TaskLabels.day(at).toLowerCase()} ${TimeFormat.clock(at)}';

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final moves = _moves;
    if (_confirming) {
      final rest = widget.minutesToBed;
      return SessionScaffold(
        key: const ValueKey('energy-confirm'),
        eyebrow: moves.length == 1 ? 'Un cambio' : '${moves.length} cambios',
        message: '¿Confirmas?',
        detail: rest == null || rest <= 0 ? 'Y descansa.' : 'Y descansa: te quedan ${rest >= 60 ? '${rest ~/ 60} h' : '$rest min'} antes de tu hora de dormir.',
        orb: OrbMood.done,
        tone: StageTone.green,
        onBack: () => setState(() => _confirming = false),
        confirmClose: false,
        actions: [
          MoodyButton(key: const ValueKey('energy-confirm-ok'), label: 'Confirmar', glow: StageTone.green.colorFor(moody.isDark), onPressed: () => Navigator.pop(context, MoveSuggested(moves))),
          MoodyButton.link(label: 'Volver', onPressed: () => setState(() => _confirming = false)),
        ],
        body: Column(
          children: [
            for (final move in moves)
              Padding(
                padding: EdgeInsets.only(bottom: context.px(6)),
                child: Row(
                  children: [
                    Expanded(child: _Box(title: move.task.title, line: move.task.scheduledStart == null ? 'Hoy' : _when(move.task.scheduledStart!), old: true)),
                    Padding(padding: EdgeInsets.symmetric(horizontal: context.px(6)), child: Icon(Icons.arrow_forward_rounded, size: context.px(13), color: moody.textMuted)),
                    Expanded(child: _Box(title: move.task.title, line: _when(move.moveTo!.gap.start))),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    final firstMovable = widget.decisions.isEmpty ? null : widget.decisions.first.task;
    return SessionScaffold(
      key: const ValueKey('energy-plan'),
      eyebrow: 'Energía ${widget.energy.round()} %',
      message: 'Esto es lo que te recomiendo',
      orb: OrbMood.alert,
      tone: StageTone.orange,
      confirmClose: false,
      actions: [
        if (moves.isNotEmpty)
          MoodyButton(key: const ValueKey('energy-move'), label: moves.length == 1 ? 'Mover la sugerida' : 'Mover las sugeridas', onPressed: () => setState(() => _confirming = true)),
        if (firstMovable != null) MoodyButton.link(key: const ValueKey('energy-myself'), label: 'Elegir yo', onPressed: () => Navigator.pop(context, ChooseMyself(firstMovable))),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.decisions.isEmpty)
            Text('No te queda nada para hoy. Descansa.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(12))),
          // `.over`: cada actividad con su veredicto y su razón.
          for (final (i, d) in widget.decisions.indexed)
            Container(
              key: ValueKey('energy-row-$i'),
              margin: EdgeInsets.only(bottom: context.px(6)),
              padding: context.pad(11, 10, 11, 10),
              decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(14)), boxShadow: MoodySurface.shadow(context)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(d.task.title, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(11.5)))),
                      Text(
                        d.today ? 'Hazla hoy' : _when(d.moveTo!.gap.start),
                        style: AppText.pill.copyWith(color: d.today ? (moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF0B9A64)) : AppColors.electricBlue, fontSize: context.px(10.5)),
                      ),
                    ],
                  ),
                  SizedBox(height: context.px(3)),
                  Text(d.reason, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.title, required this.line, this.old = false});

  final String title;
  final String line;
  final bool old;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      padding: context.pad(8, 8, 8, 8),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(12)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body.copyWith(
              color: old ? moody.textMuted : moody.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: context.px(11.5),
              decoration: old ? TextDecoration.lineThrough : null,
            ),
          ),
          Text(line, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10.5))),
        ],
      ),
    );
  }
}

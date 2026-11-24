// Qué hace: 6 · Poca energía: EN1 (cada actividad de hoy con «Hazla hoy» o a dónde
//   moverla, y su razón) y EN2 (confirmar).
// Usado por: comun/navegacion/flujos.dart
// Depende de: algoritmo/reglas_por_pilares.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/hojas_y_ventanas.dart,
//   comun/componentes/sesion_con_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, comun/navegacion/abrir_sesion_con_moody.dart,
//   modelos/actividad.dart, servicios/formato_de_hora.dart
// Notas: Nada se mueve sin confirmar.
import '../../../comun/componentes/hojas_y_ventanas.dart';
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

/// EN1 · «Esto es lo que te recomiendo»: cada actividad de hoy con «Hazla
/// hoy» o a dónde moverla, y la razón (la regla y las notas, nunca el título).
/// Nada se mueve sin confirmar en EN2.
/// Al tocar una se decide aparte. Devuelve las que faltan por mover, o `null`
/// si se cierra.
Future<List<EnergyDecision>?> showLowEnergyPlan(
  BuildContext context, {
  required List<EnergyDecision> decisions,
  required double energy,
  required Future<bool> Function(BuildContext context, EnergyDecision decision) onAccept,
  required Future<bool> Function(BuildContext context, Task task) onChoose,
  int? minutesToBed,
}) => openMoodySession<List<EnergyDecision>>(context, (_) => _LowEnergyPlan(decisions: decisions, energy: energy, minutesToBed: minutesToBed, onAccept: onAccept, onChoose: onChoose));

class _LowEnergyPlan extends StatefulWidget {
  const _LowEnergyPlan({required this.decisions, required this.energy, required this.onAccept, required this.onChoose, this.minutesToBed});

  final List<EnergyDecision> decisions;
  final double energy;
  final int? minutesToBed;
  final Future<bool> Function(BuildContext context, EnergyDecision decision) onAccept;
  final Future<bool> Function(BuildContext context, Task task) onChoose;

  @override
  State<_LowEnergyPlan> createState() => _LowEnergyPlanState();
}

class _LowEnergyPlanState extends State<_LowEnergyPlan> {
  /// EN2: confirmar los cambios.
  bool _confirming = false;

  /// Lo que ya se decidió una por una.
  final Map<EnergyDecision, String> _decided = {};

  List<EnergyDecision> get _moves => widget.decisions.where((d) => !d.today && !_decided.containsKey(d)).toList();

  /// Aceptar la de Moody, dejarla hoy o elegir.
  Future<void> _decide(EnergyDecision d) async {
    final choice = await showMoodyDialog<String>(
      context,
      maxWidth: 380,
      builder: (dialog) {
        final moody = dialog.moody;
        return SingleChildScrollView(
          key: const ValueKey('energy-decide'),
          padding: dialog.pad(18, 8, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(d.task.title, textAlign: TextAlign.center, style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: dialog.px(16))),
              SizedBox(height: dialog.px(5)),
              Text(d.reason, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: dialog.px(11))),
              SizedBox(height: dialog.px(14)),
              MoodyButton(
                key: const ValueKey('energy-accept'),
                label: d.today ? 'Aceptar: hacerla hoy' : 'Aceptar: ${_when(d.moveTo!.gap.start)}',
                onPressed: () => Navigator.pop(dialog, 'accept'),
              ),
              SizedBox(height: dialog.px(6)),
              if (!d.today) ...[MoodyButton.secondary(key: const ValueKey('energy-stay'), label: 'Dejarla hoy', onPressed: () => Navigator.pop(dialog, 'stay')), SizedBox(height: dialog.px(6))],
              MoodyButton.secondary(key: const ValueKey('energy-myself'), label: 'Elegir yo otro momento', onPressed: () => Navigator.pop(dialog, 'myself')),
              MoodyButton.link(label: 'Cancelar', onPressed: () => Navigator.pop(dialog)),
            ],
          ),
        );
      },
    );
    if (choice == null || !mounted) return;
    var done = true;
    if (choice == 'accept' && !d.today) {
      done = await widget.onAccept(context, d);
    } else if (choice == 'myself') {
      done = await widget.onChoose(context, d.task);
    }
    if (!done || !mounted) return;
    setState(() => _decided[d] = choice == 'stay' || (choice == 'accept' && d.today) ? 'Se queda hoy' : 'Movida');
    // Con todo decidido, termina; si ya no hay qué confirmar, vuelve a la lista.
    if (widget.decisions.every(_decided.containsKey)) return Navigator.pop(context, const <EnergyDecision>[]);
    if (_moves.isEmpty) setState(() => _confirming = false);
  }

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
        detail: '${rest == null || rest <= 0 ? 'Y descansa.' : 'Y descansa: te quedan ${rest >= 60 ? '${rest ~/ 60} h' : '$rest min'} antes de tu hora de dormir.'} Toca un cambio para editarlo.',
        orb: OrbMood.done,
        tone: StageTone.green,
        onBack: () => setState(() => _confirming = false),
        confirmClose: false,
        actions: [
          MoodyButton(key: const ValueKey('energy-confirm-ok'), label: 'Confirmar', onPressed: () => Navigator.pop(context, moves)),
          MoodyButton.link(label: 'Volver a la lista', onPressed: () => setState(() => _confirming = false)),
        ],
        body: Column(
          children: [
            for (final (i, move) in moves.indexed)
              Padding(
                padding: EdgeInsets.only(bottom: context.px(6)),
                child: InkWell(
                key: ValueKey('energy-confirm-$i'),
                borderRadius: BorderRadius.circular(context.px(12)),
                onTap: () => _decide(move),
                child: Row(
                  children: [
                    Expanded(child: _Box(title: move.task.title, line: move.task.scheduledStart == null ? 'Hoy' : _when(move.task.scheduledStart!), old: true)),
                    Padding(padding: EdgeInsets.symmetric(horizontal: context.px(6)), child: Icon(Icons.arrow_forward_rounded, size: context.px(13), color: moody.textMuted)),
                    Expanded(child: _Box(title: move.task.title, line: _when(move.moveTo!.gap.start))),
                  ],
                ),
                ),
              ),
          ],
        ),
      );
    }
    return SessionScaffold(
      key: const ValueKey('energy-plan'),
      eyebrow: 'Energía ${widget.energy.round()} %',
      message: 'Esto es lo que te recomiendo',
      detail: widget.decisions.isEmpty ? null : 'Toca una para aceptarla o elegir tú.',
      orb: OrbMood.alert,
      tone: StageTone.orange,
      confirmClose: false,
      actions: [
        if (moves.isNotEmpty)
          MoodyButton(key: const ValueKey('energy-move'), label: moves.length == 1 ? 'Aceptar el cambio' : 'Aceptar todos los cambios', onPressed: () => setState(() => _confirming = true)),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.decisions.isEmpty)
            Text('No te queda nada para hoy. Descansa.', textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(12))),
          // `.over`: cada actividad con su veredicto y su razón.
          for (final (i, d) in widget.decisions.indexed)
            GestureDetector(
              onTap: _decided.containsKey(d) ? null : () => _decide(d),
              child: Opacity(
              opacity: _decided.containsKey(d) ? .5 : 1,
              child: Container(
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
                        _decided[d] ?? (d.today ? 'Hazla hoy ›' : '${_when(d.moveTo!.gap.start)} ›'),
                        style: AppText.pill.copyWith(color: d.today ? (moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF10B675)) : AppColors.electricBlue, fontSize: context.px(10.5)),
                      ),
                    ],
                  ),
                  SizedBox(height: context.px(3)),
                  Text(d.reason, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(10))),
                ],
              ),
            ),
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

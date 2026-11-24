// Qué hace: 6 · La curva de energía del día y el color de cada nivel.
// Usado por: comun/componentes/anillo_de_energia.dart,
//   pantallas/energia/pantallas/tu_energia.dart
// Depende de: algoritmo/curva_de_energia.dart, comun/diseno/tema.dart
import 'package:flutter/material.dart';
import '../../../algoritmo/curva_de_energia.dart';
import '../../../comun/diseno/tema.dart';

/// Café anaranjado de la escala de energía (hacia el 35 %).
const kEnergyBrown = Color(0xFFFF9A3D);

/// Color de un nivel de energía, en escala continua y sin alarmas: azul
/// (100 %) → verde (65 %) → café anaranjado (35 %) → rojo solo cerca del 15 %.
Color energyColor(double? energy) {
  if (energy == null) return AppColors.moodNeutral;
  const stops = [
    (100.0, AppColors.electricBlue),
    (65.0, AppColors.leaf),
    (35.0, kEnergyBrown),
    (15.0, AppColors.red),
  ];
  if (energy >= stops.first.$1) return stops.first.$2;
  for (var i = 0; i < stops.length - 1; i++) {
    final (high, highColor) = stops[i];
    final (low, lowColor) = stops[i + 1];
    if (energy >= low) return Color.lerp(lowColor, highColor, (energy - low) / (high - low))!;
  }
  return stops.last.$2;
}

/// La curva del día: de despertar a dormir, con las franjas Focus sombreadas
/// y un punto en la hora actual.
class EnergyDayCurve extends StatelessWidget {
  const EnergyDayCurve({super.key, required this.curve, required this.now, required this.start, required this.current});

  final EnergyCurve curve;
  final DateTime now;
  final double start;
  final double? current;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final (wake, bed) = curve.awakeRange;
    String hour(int minute) => '${(minute ~/ 60) % 24}:${(minute % 60).toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 74,
          child: CustomPaint(
            key: const ValueKey('energy-curve'),
            painter: _CurvePainter(
              curve: curve,
              day: DateTime(now.year, now.month, now.day),
              nowMinute: now.hour * 60 + now.minute,
              start: start,
              current: current,
              grid: moody.surfaceSunken,
              focusColor: AppColors.cyan.withValues(alpha: 0.12),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Text(hour(wake), style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 10.5)),
            const Spacer(),
            Text(hour(bed), style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 10.5)),
          ],
        ),
      ],
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter({
    required this.curve,
    required this.day,
    required this.nowMinute,
    required this.start,
    required this.current,
    required this.grid,
    required this.focusColor,
  });

  final EnergyCurve curve;
  final DateTime day;
  final int nowMinute;
  final double start;
  final double? current;
  final Color grid;
  final Color focusColor;

  @override
  void paint(Canvas canvas, Size size) {
    final (wake, bed) = curve.awakeRange;
    final span = (bed - wake).clamp(1, 24 * 60);
    double x(int minute) => (minute - wake) / span * size.width;
    double y(double energy) => size.height - energy / 100 * size.height;

    // Franjas Focus.
    for (final period in curve.profile.productivePeriods) {
      final from = (period.startHour * 60).clamp(wake, bed);
      final to = (period.endHour * 60).clamp(wake, bed);
      if (to > from) canvas.drawRect(Rect.fromLTRB(x(from), 0, x(to), size.height), Paint()..color = focusColor);
    }
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      Paint()
        ..color = grid
        ..strokeWidth = 1,
    );

    // La curva sin gastos, coloreada por tramos con la escala de energía.
    const step = 15;
    Offset? previous;
    var previousEnergy = start;
    for (var minute = wake; minute <= bed; minute += step) {
      // El último punto un minuto antes de dormir (si es medianoche, no salta al día siguiente).
      final energy = curve.at(day.add(Duration(minutes: minute.clamp(wake, bed - 1))), start: start);
      final point = Offset(x(minute), y(energy));
      if (previous != null) {
        canvas.drawLine(
          previous,
          point,
          Paint()
            ..color = energyColor((energy + previousEnergy) / 2)
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round,
        );
      }
      previous = point;
      previousEnergy = energy;
    }

    final value = current;
    if (value != null && nowMinute >= wake && nowMinute <= bed) {
      final point = Offset(x(nowMinute), y(value));
      final color = energyColor(value);
      canvas.drawCircle(point, 9, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(point, 5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_CurvePainter old) => old.current != current || old.nowMinute != nowMinute || old.start != start;
}

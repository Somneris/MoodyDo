// Qué hace: 10b · Los 9 pilares con todos sus valores.
// Usado por: pantallas/como_funciona/pantallas/como_funciona_moody.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';

/// Un pilar con todos los puntos que puede dar (los de nota_por_pilares.dart).
class PillarInfo {
  const PillarInfo(this.name, this.icon, this.color, this.max, this.values);

  final String name;
  final IconData icon;
  final Color color;
  final double max;
  final List<(String, double)> values;
}

const kPillarTable = [
  PillarInfo('Energía y franjas', Icons.bolt_rounded, AppColors.leaf, 3, [
    ('Te quedaría 70 % o más', 2),
    ('De 50 a 69 %', 1.5),
    ('De 35 a 49 %', 1),
    ('De 15 a 34 %', .5),
    ('Menos de 15 %', 0),
    ('Si además es tu franja productiva, suma', 1),
  ]),
  PillarInfo('Importancia', Icons.flag_rounded, AppColors.red, 1.5, [
    ('Alta, en el primer hueco', 1.5),
    ('Alta, hoy', 1.2),
    ('Alta, mañana', .9),
    ('Alta, más adelante', .5),
    ('Media, hoy o mañana', 1),
    ('Media, más adelante', .6),
    ('Baja, cualquier día', .75),
  ]),
  PillarInfo('Jornada pedida', Icons.wb_sunny_rounded, AppColors.amber, 1.5, [('Es la que pediste', 1.5), ('No pediste ninguna', .75), ('Es otra', 0)]),
  PillarInfo('Fecha límite', Icons.event_busy_rounded, Color(0xFFFF8A1F), 1, [('2 días antes o más', 1), ('El día antes', .6), ('El mismo día', .3), ('Sin límite', .5)]),
  PillarInfo('No juntar lo exigente', Icons.hiking_rounded, Color(0xFF8660EE), 1, [('Nada exigente cerca', 1), ('Justo después de algo exigente', .5), ('Entre dos cosas exigentes', .25)]),
  PillarInfo('Carga del día', Icons.calendar_today_rounded, AppColors.electricBlue, .75, [('0 a 2 actividades', .75), ('3 o 4 actividades', .45), ('5 o más, o 6 horas', .15)]),
  PillarInfo('Tu historial', Icons.history_rounded, Color(0xFF17A2B8), .75, [('Cumples 70 % o más en esa jornada', .75), ('De 40 a 69 %', .45), ('Menos de 40 %', .15), ('Menos de 5 registros', .4)]),
  PillarInfo('Variedad del día', Icons.shuffle_rounded, Color(0xFFC46BC0), .5, [('No se repite la categoría', .5), ('Ya hay de esa categoría', .25)]),
];

String _number(double value) => value.toStringAsFixed(value * 10 % 1 == 0 ? 1 : 2).replaceAll('.', ',');

/// Los pilares, cada uno con sus valores: se toca para verlos.
class PillarTable extends StatefulWidget {
  const PillarTable({super.key});

  @override
  State<PillarTable> createState() => _PillarTableState();
}

class _PillarTableState extends State<PillarTable> {
  final _open = {0};

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    Widget line(String text, String value, {Color? color}) => Padding(
      padding: EdgeInsets.only(top: context.px(4)),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(10.5))),
          ),
          Text(value, style: AppText.pill.copyWith(color: color ?? moody.textPrimary, fontSize: context.px(10.5))),
        ],
      ),
    );
    return Column(
      children: [
        Container(
          margin: EdgeInsets.only(bottom: context.px(7)),
          padding: context.pad(12, 10, 12, 10),
          decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: MoodySurface.shadow(context)),
          child: line('1. Disponibilidad: si no cabe, nada más importa', 'filtra'),
        ),
        for (final (i, pillar) in kPillarTable.indexed)
          Container(
            margin: EdgeInsets.only(bottom: context.px(7)),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: MoodySurface.shadow(context)),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: ValueKey('pillar-$i'),
                onTap: () => setState(() => _open.contains(i) ? _open.remove(i) : _open.add(i)),
                child: Padding(
                  padding: context.pad(12, 10, 12, 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(pillar.icon, size: context.px(15), color: pillar.color),
                          SizedBox(width: context.px(7)),
                          Expanded(
                            child: Text('${i + 2}. ${pillar.name}', style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(11.5))),
                          ),
                          Text('hasta ${_number(pillar.max)}', style: AppText.pill.copyWith(color: pillar.color, fontSize: context.px(10.5))),
                          Icon(_open.contains(i) ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: context.px(14), color: moody.textMuted),
                        ],
                      ),
                      AnimatedSize(
                        duration: AppMotion.duration(context, const Duration(milliseconds: 240)),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: !_open.contains(i)
                            ? const SizedBox(width: double.infinity)
                            : Padding(
                                padding: EdgeInsets.only(top: context.px(3)),
                                child: Column(
                                  children: [
                                    for (final (text, value) in pillar.values) line(text, text.startsWith('Si además') ? '+${_number(value)}' : _number(value), color: pillar.color),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

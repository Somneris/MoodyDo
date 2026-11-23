// Qué hace: 0 · Las ruedas de hora siempre a la vista (sueño y rutinas).
// Usado por: pantallas/cuenta/componentes/editor_de_rutina.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, servicios/formato_de_hora.dart,
//   servicios/vibracion.dart
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';

import '../../servicios/vibracion.dart';
import '../../servicios/formato_de_hora.dart';
import '../diseno/escala.dart';
import '../diseno/superficies.dart';
import '../diseno/tema.dart';

/// Una rueda pequeña, como la del reloj del teléfono, siempre a la vista.
class MoodyWheel extends StatelessWidget {
  const MoodyWheel({super.key, required this.items, required this.controller, required this.onChanged, this.width = 58});

  final List<String> items;
  final FixedExtentScrollController controller;
  final ValueChanged<int> onChanged;

  /// En px del artifact.
  final double width;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Container(
      width: context.px(width),
      height: context.px(66),
      decoration: BoxDecoration(
        color: moody.isDark ? Colors.white.withValues(alpha: .06) : MoodySurface.background(context),
        borderRadius: BorderRadius.circular(context.px(12)),
      ),
      child: CupertinoPicker(
        itemExtent: context.px(20),
        scrollController: controller,
        selectionOverlay: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(color: moody.textPrimary.withValues(alpha: .07), borderRadius: BorderRadius.circular(context.px(8))),
        ),
        onSelectedItemChanged: (index) {
          Haptics.selection();
          onChanged(index);
        },
        children: [
          for (final item in items)
            Center(
              child: Text(
                item,
                maxLines: 1,
                style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: context.px(13), fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily),
              ),
            ),
        ],
      ),
    );
  }
}

/// Hora y minutos (de 5 en 5) en dos ruedas: se mueven y ya, sin abrir nada.
class TimeWheels extends StatefulWidget {
  const TimeWheels({super.key, required this.minute, required this.onChanged, this.keyPrefix = 'time'});

  /// Minutos desde medianoche.
  final int minute;
  final ValueChanged<int> onChanged;
  final String keyPrefix;

  @override
  State<TimeWheels> createState() => _TimeWheelsState();
}

class _TimeWheelsState extends State<TimeWheels> {
  late int _hour = widget.minute ~/ 60 % 24;
  late int _five = widget.minute % 60 ~/ 5;
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _minutes = FixedExtentScrollController(initialItem: _five);

  /// Mientras se acomoda sola no avisa.
  bool _quiet = false;

  @override
  void didUpdateWidget(TimeWheels old) {
    super.didUpdateWidget(old);
    final hour = widget.minute ~/ 60 % 24, five = widget.minute % 60 ~/ 5;
    if (hour == _hour && five == _five) return;
    _hour = hour;
    _five = five;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _quiet = true;
      if (_hours.hasClients) _hours.jumpToItem(hour);
      if (_minutes.hasClients) _minutes.jumpToItem(five);
      _quiet = false;
    });
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _report() {
    if (!_quiet) widget.onChanged(_hour * 60 + _five * 5);
  }

  @override
  Widget build(BuildContext context) {
    final use24 = TimeFormat.use24Hours;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MoodyWheel(
          key: ValueKey('${widget.keyPrefix}-hour'),
          width: use24 ? 42 : 60,
          controller: _hours,
          items: [for (var h = 0; h < 24; h++) use24 ? '$h' : '${TimeFormat.hour12(h)} ${h < 12 ? 'a. m.' : 'p. m.'}'],
          onChanged: (i) {
            if (_quiet) return;
            _hour = i;
            _report();
          },
        ),
        SizedBox(width: context.px(3)),
        MoodyWheel(
          key: ValueKey('${widget.keyPrefix}-minute'),
          width: 38,
          controller: _minutes,
          items: [for (var m = 0; m < 60; m += 5) m.toString().padLeft(2, '0')],
          onChanged: (i) {
            if (_quiet) return;
            _five = i;
            _report();
          },
        ),
      ],
    );
  }
}

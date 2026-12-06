// Qué hace: 0 · Las ruedas de hora siempre a la vista (sueño y rutinas).
// Usado por: pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/crear/componentes/variables_de_la_actividad.dart,
//   pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart,
//   pantallas/cuenta/pantallas/ajustes_de_notificaciones.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/entrada/componentes/practicas_del_tutorial.dart,
//   pantallas/planificar/componentes/paso_de_la_hora.dart,
//   pantallas/planificar/pantallas/conversacion.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, servicios/formato_de_hora.dart,
//   servicios/vibracion.dart
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';

import '../../servicios/formato_de_hora.dart';
import '../../servicios/vibracion.dart';
import '../diseno/escala.dart';
import '../diseno/superficies.dart';
import '../diseno/tema.dart';

/// La rueda de toda la app. Lo elegido se ve grande; lo demás apenas asoma.
class MoodyWheel extends StatefulWidget {
  const MoodyWheel({super.key, required this.items, required this.controller, required this.onChanged, this.width = 52, this.looping = false, this.warn = false, this.dim = false, this.label, this.fontSize = 15});

  /// En gris: todavía no se ha elegido nada.
  final bool dim;

  final List<String> items;
  final FixedExtentScrollController controller;
  final ValueChanged<int> onChanged;

  /// En px de la propuesta de diseño.
  final double width;
  final double fontSize;

  /// Da la vuelta (horas de 12 y minutos).
  final bool looping;

  /// En ámbar: lo elegido choca con algo.
  final bool warn;

  /// Su nombre, pequeño arriba.
  final String? label;

  @override
  State<MoodyWheel> createState() => _MoodyWheelState();
}

class _MoodyWheelState extends State<MoodyWheel> {
  late int _selected = widget.controller.initialItem % widget.items.length;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final family = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final wheel = Container(
      width: context.px(widget.width),
      height: context.px(68),
      decoration: BoxDecoration(color: moody.isDark ? Colors.white.withValues(alpha: .05) : MoodySurface.background(context), borderRadius: BorderRadius.circular(context.px(13))),
      child: CupertinoPicker(
        itemExtent: context.px(25),
        diameterRatio: 1.1,
        squeeze: 1.1,
        looping: widget.looping,
        scrollController: widget.controller,
        selectionOverlay: Container(
          margin: EdgeInsets.symmetric(horizontal: context.px(4)),
          decoration: BoxDecoration(
            color: (widget.warn ? AppColors.amber : moody.textPrimary).withValues(alpha: .07),
            borderRadius: BorderRadius.circular(context.px(9)),
            border: widget.warn ? Border.all(color: AppColors.amber, width: 1.4) : null,
          ),
        ),
        onSelectedItemChanged: (index) {
          Haptics.selection();
          setState(() => _selected = index);
          widget.onChanged(index);
        },
        children: [
          for (final (i, item) in widget.items.indexed)
            Center(
              child: Text(
                item,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: family,
                  fontSize: context.px(i == _selected ? widget.fontSize : widget.fontSize * .74),
                  fontWeight: i == _selected ? FontWeight.w800 : FontWeight.w600,
                  color: i == _selected ? (widget.warn ? AppColors.amber : widget.dim ? moody.textMuted : moody.textPrimary) : moody.textMuted.withValues(alpha: .62),
                ),
              ),
            ),
        ],
      ),
    );
    if (widget.label == null) return wheel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.label!,
          style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(8.5)),
        ),
        SizedBox(height: context.px(2)),
        wheel,
      ],
    );
  }
}

List<String> minuteLabels(int step) => [for (var m = 0; m < 60; m += step) m.toString().padLeft(2, '0')];

/// Una hora del día: hora, minutos (de 5 en 5) y, con formato de 12 horas,
/// a.m. o p.m. Al pasar de las 12, a.m./p.m. cambia solo.
class TimeWheels extends StatefulWidget {
  const TimeWheels({super.key, required this.minute, required this.onChanged, this.keyPrefix = 'time', this.warn = false, this.compact = false, this.step = 5, this.dim = false});

  /// De cuánto en cuánto van los minutos.
  final int step;

  /// En gris: todavía no se ha elegido.
  final bool dim;

  /// Minutos desde medianoche.
  final int minute;
  final ValueChanged<int> onChanged;
  final String keyPrefix;
  final bool warn;

  /// Más angostas, para poner dos horas en una fila.
  final bool compact;

  @override
  State<TimeWheels> createState() => _TimeWheelsState();
}

class _TimeWheelsState extends State<TimeWheels> {
  final _use24 = TimeFormat.use24Hours;
  late int _hour = widget.minute ~/ 60 % 24;
  late int _five = widget.minute % 60 ~/ widget.step;
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _minutes = FixedExtentScrollController(initialItem: _five);
  late final _half = FixedExtentScrollController(initialItem: _hour >= 12 ? 1 : 0);

  /// Con 12 horas la rueda da la vuelta: la posición más esto es la hora.
  int _shift = 0;

  /// Mientras se acomoda sola no avisa.
  bool _quiet = false;

  @override
  void didUpdateWidget(TimeWheels old) {
    super.didUpdateWidget(old);
    final hour = widget.minute ~/ 60 % 24, five = widget.minute % 60 ~/ widget.step;
    if (hour == _hour && five == _five) return;
    _hour = hour;
    _five = five;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _quiet = true;
      _shift = 0;
      if (_hours.hasClients) _hours.jumpToItem(hour);
      if (_minutes.hasClients) _minutes.jumpToItem(five);
      if (!_use24 && _half.hasClients) _half.jumpToItem(hour >= 12 ? 1 : 0);
      _quiet = false;
    });
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _half.dispose();
    super.dispose();
  }

  void _report() {
    if (!_quiet) widget.onChanged(_hour * 60 + _five * widget.step);
  }

  void _onHour(int index) {
    if (_quiet) return;
    final before = _hour;
    _hour = _use24 ? index : (_hours.selectedItem + _shift) % 24;
    if (!_use24 && (before >= 12) != (_hour >= 12) && _half.hasClients) {
      _quiet = true;
      _half.animateToItem(_hour >= 12 ? 1 : 0, duration: AppMotion.duration(context, const Duration(milliseconds: 220)), curve: Curves.easeOutCubic).whenComplete(() => _quiet = false);
      widget.onChanged(_hour * 60 + _five * widget.step);
      return;
    }
    _report();
  }

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(width: context.px(3));
    final big = widget.compact ? 38.0 : 52.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MoodyWheel(
          key: ValueKey('${widget.keyPrefix}-hour'),
          width: big,
          warn: widget.warn,
          dim: widget.dim,
          looping: !_use24,
          controller: _hours,
          items: _use24 ? [for (var h = 0; h < 24; h++) '$h'] : [for (var h = 0; h < 12; h++) '${TimeFormat.hour12(h)}'],
          onChanged: _onHour,
        ),
        gap,
        MoodyWheel(
          key: ValueKey('${widget.keyPrefix}-minute'),
          width: big,
          warn: widget.warn,
          dim: widget.dim,
          looping: true,
          controller: _minutes,
          items: minuteLabels(widget.step),
          onChanged: (i) {
            if (_quiet) return;
            _five = i;
            _report();
          },
        ),
        if (!_use24) ...[
          gap,
          MoodyWheel(
            key: ValueKey('${widget.keyPrefix}-half'),
            width: widget.compact ? 34 : 40,
            fontSize: 11.5,
            warn: widget.warn,
            dim: widget.dim,
            controller: _half,
            items: const ['a.m.', 'p.m.'],
            onChanged: (i) {
              if (_quiet) return;
              final hour = _hour % 12 + 12 * i;
              _shift = (_shift + hour - _hour) % 24;
              _hour = hour;
              _report();
            },
          ),
        ],
      ],
    );
  }
}

/// Cuánto dura: horas y minutos (de 5 en 5), con las mismas ruedas.
class DurationWheels extends StatefulWidget {
  const DurationWheels({super.key, required this.minutes, required this.onChanged, this.keyPrefix = 'duration', this.maxHours = 15, this.step = 5});

  final int step;

  final int? minutes;

  /// `null` con las dos en cero.
  final ValueChanged<int?> onChanged;
  final String keyPrefix;
  final int maxHours;

  @override
  State<DurationWheels> createState() => _DurationWheelsState();
}

class _DurationWheelsState extends State<DurationWheels> {
  late int _hour = ((widget.minutes ?? 0) ~/ 60).clamp(0, widget.maxHours);
  late int _five = (widget.minutes ?? 0) % 60 ~/ widget.step;
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _minutes = FixedExtentScrollController(initialItem: _five);

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _report() {
    final total = _hour * 60 + _five * widget.step;
    widget.onChanged(total == 0 ? null : total);
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      MoodyWheel(
        key: ValueKey('${widget.keyPrefix}-hours-inline'),
        label: 'Horas',
        controller: _hours,
        items: [for (var h = 0; h <= widget.maxHours; h++) '$h'],
        onChanged: (i) {
          _hour = i;
          _report();
        },
      ),
      SizedBox(width: context.px(3)),
      MoodyWheel(
        key: ValueKey('${widget.keyPrefix}-minutes-inline'),
        label: 'Minutos',
        looping: true,
        controller: _minutes,
        items: minuteLabels(widget.step),
        onChanged: (i) {
          _five = i;
          _report();
        },
      ),
    ],
  );
}

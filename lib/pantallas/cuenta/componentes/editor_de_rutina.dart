// Qué hace: 10 · Crear o editar una rutina en una hoja desde abajo, con las ruedas
//   a la vista.
// Usado por: pantallas/agenda/pantallas/pantalla_agenda.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/hojas_y_ventanas.dart, comun/componentes/ruedas_de_hora.dart,
//   comun/diseno/escala.dart, comun/diseno/tema.dart, modelos/perfil.dart,
//   servicios/formato_de_hora.dart
import '../../../comun/componentes/hojas_y_ventanas.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import '../../../modelos/perfil.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/ruedas_de_hora.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';

/// Rango editable (días + inicio/fin) con un nombre opcional para rutinas.
class EditableRange {
  EditableRange({
    required this.days,
    required this.start,
    required this.end,
    this.name = '',
    this.icon,
  });

  /// El icono elegido (clave de [kRoutineIcons]).
  String? icon;

  factory EditableRange.from(WeeklyTimeRange range, {String name = '', String? icon}) =>
      EditableRange(
        days: {...range.weekdays},
        start: TimeOfDay(hour: range.startMinuteOfDay ~/ 60, minute: range.startMinuteOfDay % 60),
        end: range.endMinuteOfDay == 1440
            ? const TimeOfDay(hour: 23, minute: 59)
            : TimeOfDay(hour: range.endMinuteOfDay ~/ 60, minute: range.endMinuteOfDay % 60),
        name: name,
        icon: icon,
      );

  Set<Weekday> days;
  TimeOfDay start;
  TimeOfDay end;
  String name;

  int get _startMinutes => start.hour * 60 + start.minute;
  int get _endMinutes {
    final minutes = end.hour * 60 + end.minute;
    return minutes == 23 * 60 + 59 ? 1440 : minutes;
  }

  String? get error {
    if (days.isEmpty) return 'Elige al menos un día.';
    if (_endMinutes <= _startMinutes) return 'La hora final debe ser posterior a la inicial.';
    return null;
  }

  WeeklyTimeRange toRange() => WeeklyTimeRange(
    weekdays: days,
    startMinuteOfDay: _startMinutes,
    endMinuteOfDay: _endMinutes,
  );

  /// `Lun a Vie`, `Todos los días` o `Lun, Mié`.
  String get daysLabel => describeDays(days);

  String get hoursLabel =>
      '${TimeFormat.parts(start.hour, start.minute)} – ${TimeFormat.parts(end.hour, end.minute)}';
}

/// Resume un conjunto de días de la semana.
String describeDays(Set<Weekday> days) {
  final ordered = Weekday.values.where(days.contains).toList();
  if (ordered.length == 7) return 'Todos los días';
  final consecutive = ordered.length >= 3 && ordered.last.index - ordered.first.index == ordered.length - 1;
  if (consecutive) {
    return '${TaskLabels.weekdaysShort[ordered.first.index]} a ${TaskLabels.weekdaysShort[ordered.last.index]}';
  }
  return ordered.map((day) => TaskLabels.weekdaysShort[day.index]).join(', ');
}

/// Las letras de los días, como en el artifact: «L–D», «L–V» o «L, X, V».
String compactDays(Set<Weekday> days) {
  const letters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
  final ordered = Weekday.values.where(days.contains).toList();
  if (ordered.isEmpty) return '';
  final consecutive = ordered.length >= 3 && ordered.last.index - ordered.first.index == ordered.length - 1;
  if (consecutive) return '${letters[ordered.first.index]}–${letters[ordered.last.index]}';
  return ordered.map((day) => letters[day.index]).join(', ');
}

/// «L–D 12–13»: los días y las horas, cortos.
String compactRange(EditableRange range) {
  final end = range._endMinutes;
  final endText = end == 1440 ? '24' : TimeFormat.compact(end ~/ 60, end % 60);
  return '${compactDays(range.days)} ${TimeFormat.compact(range.start.hour, range.start.minute)}–$endText';
}

/// El icono de una rutina según su nombre (🍽 Almuerzo, 🚌 Transporte…).
IconData routineIcon(String name, [String? chosen]) {
  if (kRoutineIcons[chosen] case final icon?) return icon;
  final n = name.toLowerCase();
  bool has(List<String> words) => words.any(n.contains);
  if (has(['almuerzo', 'comida', 'cena', 'desayuno', 'comer', 'merienda'])) return Icons.restaurant_rounded;
  if (has(['transporte', 'bus', 'viaje', 'camino', 'traslado', 'metro', 'carro'])) return Icons.directions_bus_rounded;
  if (has(['clase', 'universidad', 'colegio', 'estudio', 'curso'])) return Icons.school_rounded;
  if (has(['trabajo', 'oficina', 'turno'])) return Icons.work_rounded;
  if (has(['gimnasio', 'deporte', 'entren', 'correr', 'fútbol', 'futbol'])) return Icons.fitness_center_rounded;
  if (has(['descanso', 'siesta', 'dormir'])) return Icons.bedtime_rounded;
  if (has(['misa', 'iglesia', 'medita', 'yoga'])) return Icons.self_improvement_rounded;
  return Icons.repeat_rounded;
}

/// Los iconos que se pueden elegir para una rutina.
const kRoutineIcons = <String, IconData>{
  'food': Icons.restaurant_rounded,
  'study': Icons.school_rounded,
  'work': Icons.work_rounded,
  'bus': Icons.directions_bus_rounded,
  'sport': Icons.fitness_center_rounded,
  'rest': Icons.bedtime_rounded,
  'pet': Icons.pets_rounded,
  'calm': Icons.self_improvement_rounded,
  'home': Icons.home_rounded,
  'shop': Icons.shopping_cart_rounded,
  'music': Icons.music_note_rounded,
  'book': Icons.menu_book_rounded,
  'health': Icons.medication_rounded,
  'family': Icons.family_restroom_rounded,
  'other': Icons.repeat_rounded,
};

/// Cómo se llama cada icono en la lista.
const _iconNames = <String, String>{
  'food': 'Comida',
  'study': 'Estudio',
  'work': 'Trabajo',
  'bus': 'Transporte',
  'sport': 'Deporte',
  'rest': 'Descanso',
  'pet': 'Mascota',
  'calm': 'Meditar',
  'home': 'Casa',
  'shop': 'Compras',
  'music': 'Música',
  'book': 'Lectura',
  'health': 'Salud',
  'family': 'Familia',
  'other': 'Otra',
};

/// La lista de iconos de una rutina.
class _IconList extends StatelessWidget {
  const _IconList({required this.selected});

  final String? selected;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    const color = Color(0xFF17A2B8);
    return SheetScaffold(
      title: 'Elige un icono',
      children: [
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: context.px(6),
          crossAxisSpacing: context.px(6),
          childAspectRatio: 1.25,
          children: [
            for (final MapEntry(:key, :value) in kRoutineIcons.entries)
              Material(
                color: key == selected ? color.withValues(alpha: .18) : moody.surfaceSunken,
                borderRadius: BorderRadius.circular(context.px(14)),
                child: InkWell(
                  key: ValueKey('routine-icon-$key'),
                  borderRadius: BorderRadius.circular(context.px(14)),
                  onTap: () => Navigator.pop(context, key),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(value, size: context.px(20), color: key == selected ? color : moody.textSecondary),
                      SizedBox(height: context.px(3)),
                      Text(_iconNames[key] ?? '', style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(9.5))),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Resultado del panel: el rango guardado o la orden de eliminarlo.
class RangeEditResult {
  const RangeEditResult.saved(EditableRange this.range) : delete = false;
  const RangeEditResult.deleted() : range = null, delete = true;

  final EditableRange? range;
  final bool delete;
}

Future<RangeEditResult?> showRangeEditor(
  BuildContext context, {
  EditableRange? range,
  bool withName = true,
}) => showModalBottomSheet<RangeEditResult>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
  builder: (_) => _RangeEditor(range: range, withName: withName),
);

class _RangeEditor extends StatefulWidget {
  const _RangeEditor({required this.range, required this.withName});

  final EditableRange? range;
  final bool withName;

  @override
  State<_RangeEditor> createState() => _RangeEditorState();
}

class _RangeEditorState extends State<_RangeEditor> {
  late String? _icon = widget.range?.icon;

  late final _name = TextEditingController(text: widget.range?.name ?? '');
  late final Set<Weekday> _days = {...?widget.range?.days};

  /// Las ruedas están siempre a la vista; una rutina nueva empieza al mediodía.
  late TimeOfDay _start = widget.range?.start ?? const TimeOfDay(hour: 12, minute: 0);
  late TimeOfDay _end = widget.range?.end ?? const TimeOfDay(hour: 13, minute: 0);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  EditableRange get _draft => EditableRange(days: {..._days}, start: _start, end: _end, name: _name.text.trim(), icon: _icon);

  String? get _problem => _days.isEmpty ? null : _draft.error;

  bool get _valid => _draft.error == null && (!widget.withName || _draft.name.isNotEmpty);

  bool get _changed {
    final old = widget.range;
    return old == null || old.name != _draft.name || old.icon != _icon || old.start != _start || old.end != _end || !setEquals(old.days, _days);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final existing = widget.range != null;
    Widget label(String text) => Padding(
      padding: EdgeInsets.only(top: context.px(12), bottom: context.px(6)),
      child: Text(text, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9.5))),
    );
    Widget time(String text, String prefix, TimeOfDay value, ValueChanged<TimeOfDay> onPick) => Column(
      children: [
        Text(text, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w700, fontSize: context.px(9))),
        SizedBox(height: context.px(3)),
        TimeWheels(
          keyPrefix: prefix,
          minute: value.hour * 60 + value.minute,
          onChanged: (minute) => onPick(TimeOfDay(hour: minute ~/ 60, minute: minute % 60)),
        ),
      ],
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          key: const ValueKey('range-sheet'),
          padding: context.pad(14, 9, 14, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.withName ? routineIcon(_name.text, _icon) : Icons.schedule_rounded, size: context.px(12), color: const Color(0xFF17A2B8)),
                  SizedBox(width: context.px(4)),
                  Text(
                    widget.withName ? (existing ? 'Rutina' : 'Nueva rutina') : (existing ? 'Horario' : 'Nuevo horario'),
                    style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9)),
                  ),
                ],
              ),
              if (widget.withName) ...[
                TextField(
                  key: const ValueKey('range-name'),
                  controller: _name,
                  onChanged: (_) => setState(() {}),
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(21)),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: '¿Qué actividad es?',
                    hintStyle: AppText.headline.copyWith(color: moody.textMuted, fontSize: context.px(21)),
                  ),
                ),
                SizedBox(height: context.px(4)),
                // El icono: se elige aparte, en una lista.
                Center(
                  child: InkWell(
                    key: const ValueKey('routine-icon-pick'),
                    borderRadius: BorderRadius.circular(99),
                    onTap: () async {
                      FocusScope.of(context).unfocus();
                      final picked = await showMoodySheet<String>(context, builder: (context) => _IconList(selected: _icon));
                      if (picked != null && mounted) setState(() => _icon = picked);
                    },
                    child: Container(
                      padding: context.pad(10, 6, 12, 6),
                      decoration: BoxDecoration(color: const Color(0xFF17A2B8).withValues(alpha: .14), borderRadius: BorderRadius.circular(99)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_icon == null ? Icons.add_rounded : routineIcon(_name.text, _icon), size: context.px(15), color: const Color(0xFF17A2B8)),
                          SizedBox(width: context.px(5)),
                          Text(_icon == null ? 'Elegir icono' : 'Cambiar icono', style: AppText.pill.copyWith(color: const Color(0xFF17A2B8), fontSize: context.px(10.5))),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              label('¿A qué hora?'),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    time('Empieza', 'range-start', _start, (value) => setState(() => _start = value)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: context.px(8)),
                      child: Icon(Icons.arrow_forward_rounded, size: context.px(12), color: moody.textMuted),
                    ),
                    time('Termina', 'range-end', _end, (value) => setState(() => _end = value)),
                  ],
                ),
              ),
              label('¿Qué días?'),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final day in Weekday.values)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: context.px(2.5)),
                      child: Semantics(
                        selected: _days.contains(day),
                        button: true,
                        child: InkResponse(
                          key: ValueKey('range-day-${day.name}'),
                          radius: context.px(16),
                          onTap: () => setState(() => _days.contains(day) ? _days.remove(day) : _days.add(day)),
                          child: AnimatedContainer(
                            duration: AppMotion.duration(context, const Duration(milliseconds: 160)),
                            width: context.px(26),
                            height: context.px(26),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: _days.contains(day) ? const Color(0xFF1C8F66) : moody.surfaceSunken),
                            child: Text(
                              const ['L', 'M', 'X', 'J', 'V', 'S', 'D'][day.index],
                              style: AppText.pill.copyWith(color: _days.contains(day) ? Colors.white : moody.textSecondary, fontSize: context.px(10.5)),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (_problem != null)
                Padding(
                  padding: EdgeInsets.only(top: context.px(6)),
                  child: Text(_problem!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
                ),
              SizedBox(height: context.px(14)),
              MoodyButton(
                key: const ValueKey('range-save'),
                label: 'Guardar',
                onPressed: _valid && _changed ? () => Navigator.pop(context, RangeEditResult.saved(_draft)) : null,
              ),
              MoodyButton.link(key: const ValueKey('range-cancel'), label: 'Cancelar', onPressed: () => Navigator.pop(context)),
              if (existing)
                MoodyButton.link(key: const ValueKey('range-delete'), label: 'Eliminar', onPressed: () => Navigator.pop(context, const RangeEditResult.deleted())),
            ],
          ),
        ),
      ),
    );
  }
}

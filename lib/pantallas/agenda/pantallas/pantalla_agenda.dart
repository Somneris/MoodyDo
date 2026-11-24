// Qué hace: 7 · Agenda: mes (AG1), semana (AG2) y el día (AG3–AG5), con «Hoy» y
//   «Listas».
// Usado por: pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/cambio_rodante.dart, comun/diseno/escala.dart,
//   comun/diseno/tema.dart, comun/navegacion/dentro_de_agenda.dart,
//   comun/navegacion/flujos.dart, estado/controlador_de_la_app.dart,
//   modelos/actividad.dart, modelos/perfil.dart,
//   pantallas/agenda/componentes/controles_de_agenda.dart,
//   pantallas/agenda/componentes/rejilla_del_dia.dart,
//   pantallas/agenda/componentes/tarjeta_de_agenda.dart,
//   pantallas/agenda/componentes/vista_dia.dart,
//   pantallas/agenda/componentes/vista_mes.dart,
//   pantallas/agenda/componentes/vista_semana.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/cuenta/componentes/editor_de_rutina.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart, servicios/cerrar_teclado.dart,
//   servicios/vibracion.dart, paquete provider
import '../componentes/tarjeta_de_agenda.dart';
import '../../cuenta/componentes/editor_de_rutina.dart';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';

import '../../../modelos/actividad.dart';
import '../../../modelos/perfil.dart';
import '../../../servicios/vibracion.dart';
import '../../../servicios/cerrar_teclado.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import '../componentes/rejilla_del_dia.dart';
import '../../crear/componentes/barra_de_crear.dart' show kFloatingBarClearance;
import '../componentes/vista_mes.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/componentes/cambio_rodante.dart';
import '../../../comun/navegacion/dentro_de_agenda.dart';
import '../../../comun/navegacion/flujos.dart';
import '../../listas/pantallas/pantalla_listas.dart';
import '../componentes/controles_de_agenda.dart';
import '../componentes/vista_semana.dart';
import '../componentes/vista_dia.dart';

const _weekdayNames = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

/// Calendario: el mes en semanas que se desplazan en vertical y, al tocar un
/// día, su línea de tiempo completa. Tocar un espacio vacío crea a esa hora y
/// las rutinas se pueden modificar desde aquí.
class AgendaScreen extends StatefulWidget {
  const AgendaScreen({super.key, required this.onCreateAt, this.creatingAt, this.openDay, this.onAdd});

  /// El «+» de la semana y del día: abre la barra para escribir.
  final VoidCallback? onAdd;

  /// Pide abrir un día desde fuera (por ejemplo, «Ver» en el reposo).
  final ValueListenable<DayRequest?>? openDay;

  /// Hora en la que se está creando una actividad, para señalarla en la rejilla.
  final ValueListenable<DateTime?>? creatingAt;

  /// Abre la creación con esa fecha y hora.
  final ValueChanged<DateTime> onCreateAt;

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

/// Un día que hay que abrir en la Agenda, con lo que se debe resaltar.
class DayRequest {
  const DayRequest(this.day, {this.focusId, this.unmarked = false});

  final DateTime day;
  final String? focusId;
  final bool unmarked;
}

class _AgendaScreenState extends State<AgendaScreen> {
  @override
  void initState() {
    super.initState();
    widget.openDay?.addListener(_onRequest);
    // Si el pedido llegó antes de crear la pantalla, se atiende ahora.
    final request = widget.openDay?.value;
    if (request != null) {
      _day = _dayOf(request.day);
      _focus = _day;
      _highlight = request.focusId;
      _unmarked = request.unmarked;
    }
  }

  @override
  void didUpdateWidget(AgendaScreen old) {
    super.didUpdateWidget(old);
    if (old.openDay != widget.openDay) {
      old.openDay?.removeListener(_onRequest);
      widget.openDay?.addListener(_onRequest);
    }
  }

  @override
  void dispose() {
    widget.openDay?.removeListener(_onRequest);
    _visibleMonth.dispose();
    super.dispose();
  }

  void _onRequest() {
    final request = widget.openDay?.value;
    if (request == null || !mounted) return;
    setState(() {
      _day = _dayOf(request.day);
      _focus = _day;
      _untimedOpen = false;
      _highlight = request.focusId;
      _unmarked = request.unmarked;
      _requests++;
    });
  }

  /// Actividad que se resalta al llegar desde «Ver».
  String? _highlight;
  bool _unmarked = false;

  /// Cambia con cada «Ver», para repetir el brillo.
  int _requests = 0;

  /// Día abierto; `null` muestra el mes.
  DateTime? _day;

  /// Último día abierto, para que el mes vuelva a mostrarlo.
  DateTime? _focus;

  /// Semana en lugar de mes, y su lunes.
  bool _week = false;
  late DateTime _weekStart = () {
    final today = _dayOf(DateTime.now());
    return today.subtract(Duration(days: today.weekday - 1));
  }();

  /// La lista completa sin horario ocupa temporalmente el sitio de la rejilla.
  bool _untimedOpen = false;

  /// Tarjetas sin horario visibles sobre la rejilla.
  static const _untimedVisible = 2;

  static DateTime _dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

  void _open(DateTime day) {
    Haptics.selection();
    dismissKeyboard();
    setState(() {
      _highlight = null;
      _unmarked = false;
      _day = _dayOf(day);
      _focus = _day;
      _untimedOpen = false;
    });
  }

  void _backToMonth() {
    Haptics.selection();
    dismissKeyboard();
    setState(() => _day = null);
  }

  List<AgendaItem> _itemsFor(AppController controller, DateTime day) {
    final tasks = controller.tasksOn(day).where((task) => !task.isNote && task.resolution != TaskResolution.cancelled);
    final items = <(int, AgendaItem)>[
      for (final task in tasks)
        (
          task.scheduledStart == null ? 24 * 60 : task.scheduledStart!.hour * 60 + task.scheduledStart!.minute,
          AgendaItem(
            id: task.id,
            title: task.title,
            kind: task.isEvent ? AgendaKind.event : AgendaKind.task,
            start: task.allDay ? null : task.scheduledStart,
            done: task.isClosed,
            late: controller.isPastDue(task),
            category: task.category,
          ),
        ),
      for (final routine in controller.routinesOn(day))
        (
          routine.start,
          AgendaItem(
            title: routine.name,
            kind: AgendaKind.routine,
            routine: routine,
            start: DateTime(day.year, day.month, day.day).add(Duration(minutes: routine.start)),
          ),
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, item) in items) item];
  }

  Future<void> _editRoutine(AppController controller, RoutineBlock block) async {
    final index = block.index;
    if (index == null || index >= controller.profile.fixedRoutines.length) return;
    final routine = controller.profile.fixedRoutines[index];
    final result = await showRangeEditor(context, range: EditableRange.from(routine.timeRange, name: routine.name, icon: routine.icon));
    if (result == null || !mounted) return;
    final range = result.range;
    final saved = await controller.updateRoutine(
      index,
      result.delete || range == null
          ? null
          : FixedRoutine(name: range.name.trim().isEmpty ? routine.name : range.name.trim(), timeRange: range.toRange(), icon: range.icon),
    );
    if (mounted) AppFlows.showResult(context, saved);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final day = _day;
    final inside = InsideAgenda.of(context);
    if (inside != null && (ModalRoute.of(context)?.isCurrent ?? true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
        inside.light.value = const AgendaLight();
        inside.scroll.value = 0;
      });
    }
    final add = widget.onAdd;
    return Stack(
      children: [
        Positioned.fill(child: _views(context, controller, day)),
        // `.plus`: en la semana y en el día (en el mes se toca un día).
        if (add != null && (day != null || _week))
          Positioned(
            right: context.px(16),
            bottom: context.px(6) + MediaQuery.paddingOf(context).bottom,
            child: AddButton(onTap: add),
          ),
      ],
    );
  }

  Widget _views(BuildContext context, AppController controller, DateTime? day) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: AnimatedSwitcher(
          duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => _zoom(child, animation, closer: child.key != const ValueKey('calendar-overview')),
          child: day == null ? KeyedSubtree(key: const ValueKey('calendar-overview'), child: _overview(context, controller)) : KeyedSubtree(key: ValueKey('calendar-day-$day'), child: _dayView(context, controller, day)),
        ),
      ),
    );
  }

  /// Abre lo que se tocó en el mes o la semana: la actividad o la rutina.
  void _openItem(AppController controller, AgendaItem item) {
    final task = controller.taskById(item.id);
    if (task != null) {
      AppFlows.openTask(context, task);
    } else if (item.routine case final routine?) {
      _editRoutine(controller, routine);
    }
  }

  /// Acercarse: del mes a la semana o al día crece desde dentro; al volver, se
  /// aleja.
  Widget _zoom(Widget child, Animation<double> animation, {required bool closer}) => FadeTransition(
    opacity: animation,
    child: ScaleTransition(scale: Tween(begin: closer ? .8 : 1.22, end: 1.0).animate(animation), child: child),
  );

  /// El mes y la semana comparten pantalla: solo cambian el título y lo que va
  /// debajo de los botones.
  Widget _overview(BuildContext context, AppController controller) {
    final duration = AppMotion.duration(context, const Duration(milliseconds: 260));
    final today = _dayOf(controller.now);
    Widget swap(Widget child) => AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => _zoom(child, animation, closer: child.key == const ValueKey('calendar-week')),
      child: child,
    );
    return Column(
      children: [
        SizedBox(
          height: math.max(52, context.px(34)),
          child: RollingSwitcher(
            alignment: Alignment.centerLeft,
            child: _week ? KeyedSubtree(key: const ValueKey('week-header'), child: _weekHeader(context)) : KeyedSubtree(key: const ValueKey('month-header'), child: _monthHeader(context, today)),
          ),
        ),
        _controls(controller),
        Expanded(
          child: swap(
            _week
                ? KeyedSubtree(
                    key: const ValueKey('calendar-week'),
                    child: WeekView(
                      today: today,
                      start: _weekStart,
                      itemsFor: (date) => _itemsFor(controller, date),
                      onOpenDay: _open,
                      onOpenItem: (item) => _openItem(controller, item),
                      onToggle: (id) {
                        final task = controller.taskById(id);
                        if (task != null) AppFlows.toggleComplete(context, task);
                      },
                    ),
                  )
                : KeyedSubtree(
                    key: const ValueKey('calendar-month'),
                    child: MonthAgenda(
                      key: _monthKey,
                      today: controller.now,
                      focus: _focus,
                      itemsFor: (date) => _itemsFor(controller, date),
                      onOpenDay: _open,
                      onOpenItem: (item) => _openItem(controller, item),
                      onMonth: (month) => _visibleMonth.value = month,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  final _monthKey = GlobalKey<MonthAgendaState>(debugLabel: 'month');
  final _visibleMonth = ValueNotifier<DateTime?>(null);

  Widget _monthHeader(BuildContext context, DateTime today) => ValueListenableBuilder<DateTime?>(
    valueListenable: _visibleMonth,
    builder: (context, visible, _) {
      final base = visible ?? _focus ?? today;
      final month = DateTime(base.year, base.month);
      final name = TaskLabels.months[month.month - 1];
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: RollingSwitcher(
                alignment: Alignment.centerLeft,
                child: AgendaTitles(key: ValueKey('month-title-${month.year}-${month.month}'), title: '${name[0].toUpperCase()}${name.substring(1)}', line: '${month.year}'),
              ),
            ),
            if (month != DateTime(today.year, today.month))
              TextButton(
                key: const ValueKey('calendar-today'),
                onPressed: () => _monthKey.currentState?.goToday(),
                child: Text('Este mes', style: AppText.pill.copyWith(color: Colors.white)),
              ),
          ],
        ),
      );
    },
  );

  Widget _weekHeader(BuildContext context) {
    final end = _weekStart.add(const Duration(days: 6));
    final month = TaskLabels.months[end.month - 1];
    void shift(int weeks) => setState(() => _weekStart = DateTime(_weekStart.year, _weekStart.month, _weekStart.day + 7 * weeks));
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 6, 0),
      child: Row(
        children: [
          Expanded(child: AgendaTitles(titleKey: const ValueKey('week-title'), title: 'Semana del ${_weekStart.day} al ${end.day}', line: '${month[0].toUpperCase()}${month.substring(1)} ${end.year}')),
          IconButton(tooltip: 'Semana anterior', onPressed: () => shift(-1), icon: const Icon(Icons.chevron_left_rounded, color: Colors.white)),
          IconButton(tooltip: 'Semana siguiente', onPressed: () => shift(1), icon: const Icon(Icons.chevron_right_rounded, color: Colors.white)),
        ],
      ),
    );
  }

  /// Mes o Semana, «Hoy» (abre el día de hoy) y «Listas».
  Widget _controls(AppController controller) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  MonthWeekSwitch(
                    week: _week,
                    onChanged: (week) {
                      Haptics.selection();
                      setState(() {
                        _week = week;
                        final today = _dayOf(controller.now);
                        _weekStart = today.subtract(Duration(days: today.weekday - 1));
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  AgendaPill(key: const ValueKey('agenda-today'), label: 'Hoy', solid: true, onTap: () => _open(controller.now)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        AgendaPill(
          key: const ValueKey('agenda-lists'),
          label: 'Listas',
          icon: Icons.format_list_bulleted_rounded,
          onTap: () => Navigator.of(context).push(pageRoute<void>(context, (_) => const ListsScreen())),
        ),
      ],
    ),
  );

  Widget _dayView(BuildContext context, AppController controller, DateTime day) {
    final moody = context.moody;
    final today = _dayOf(controller.now);
    final dayTasks = controller.tasksOn(day);
    final untimed = dayTasks.where((task) => task.scheduledStart == null).toList()
      ..sort((a, b) => (a.isActive ? 0 : 1).compareTo(b.isActive ? 0 : 1));
    final hiddenUntimed = untimed.length - _untimedVisible;
    final month = TaskLabels.months[day.month - 1];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('calendar-back'),
                tooltip: _week ? 'Volver a la semana' : 'Volver al mes',
                onPressed: _backToMonth,
                icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 28),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      day == today ? 'Hoy, ${_weekdayNames[day.weekday - 1].toLowerCase()} ${day.day}' : '${_weekdayNames[day.weekday - 1]} ${day.day}',
                      key: const ValueKey('calendar-day-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(19), fontWeight: FontWeight.w800),
                    ),
                    Text(_daySubtitle(controller, day, month), style: AppText.caption.copyWith(color: Colors.white)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Día anterior',
                visualDensity: VisualDensity.compact,
                onPressed: () => _open(day.subtract(const Duration(days: 1))),
                icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
              ),
              IconButton(
                tooltip: 'Día siguiente',
                visualDensity: VisualDensity.compact,
                onPressed: () => _open(DateTime(day.year, day.month, day.day + 1)),
                icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ),
              if (day != today) AgendaPill(label: 'Hoy', solid: true, onTap: () => _open(controller.now)),
            ],
          ),
        ),
        if (!_untimedOpen || hiddenUntimed <= 0) ...[
          if (untimed.isNotEmpty) SizedBox(height: context.px(10)),
          for (final task in untimed.take(_untimedVisible))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: UntimedTile(
                task: task,
                onOpen: () => AppFlows.openTask(context, task),
                onToggle: () => AppFlows.toggleComplete(context, task),
              ),
            ),
          if (hiddenUntimed > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: ActionChip(
                key: const ValueKey('untimed-more'),
                visualDensity: VisualDensity.compact,
                labelStyle: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700),
                label: Text('+$hiddenUntimed ${hiddenUntimed == 1 ? 'actividad' : 'actividades'} sin horario'),
                onPressed: () {
                  Haptics.selection();
                  setState(() => _untimedOpen = true);
                },
              ),
            ),
        ],
        // La rejilla empieza debajo de la luz, para que se lea la primera hora.
        SizedBox(height: context.px(untimed.isEmpty ? 22 : 4)),
        Expanded(
          child: AnimatedSwitcher(
            duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
            child: _untimedOpen && hiddenUntimed > 0
                ? ListView(
                    key: const ValueKey('untimed-list'),
                    padding: EdgeInsets.fromLTRB(16, 6, 16, kFloatingBarClearance + MediaQuery.paddingOf(context).bottom),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('Sin horario · ${untimed.length}', style: AppText.cardTitle.copyWith(color: moody.textPrimary, fontSize: context.px(9.8))),
                          ),
                          TextButton(
                            key: const ValueKey('untimed-close'),
                            onPressed: () => setState(() => _untimedOpen = false),
                            child: const Text('Cerrar'),
                          ),
                        ],
                      ),
                      for (final task in untimed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: UntimedTile(
                            task: task,
                            onOpen: () => AppFlows.openTask(context, task),
                            onToggle: () => AppFlows.toggleComplete(context, task),
                          ),
                        ),
                    ],
                  )
                : DayGridView(
                    key: ValueKey('page-title-Calendario-$day-$_requests'),
                    day: day,
                    tasks: dayTasks,
                    creatingAt: widget.creatingAt,
                    onCreateAt: widget.onCreateAt,
                    onOpenRoutine: (block) => _editRoutine(controller, block),
                    focusId: _highlight,
                    showUnmarked: _unmarked,
                  ),
          ),
        ),
      ],
    );
  }
}

/// «1 de 3 hechas» o el mes y el año.
String _daySubtitle(AppController controller, DateTime day, String month) {
  final tasks = controller.tasksOn(day).where((task) => !task.isNote).toList();
  if (tasks.isEmpty) return '${month[0].toUpperCase()}${month.substring(1)} ${day.year}';
  final done = tasks.where((task) => task.isCompleted).length;
  return '$done de ${tasks.length} hechas';
}

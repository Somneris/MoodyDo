// Qué hace: 7 · Agenda: mes (AG1), semana (AG2) y el día (AG3–AG5), con «Hoy» y
//   «Listas».
// Usado por: pantallas/s00_lenguaje_visual/marco.dart
// Depende de: models/task.dart, models/user_profile.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s02_escribir/barra.dart,
//   pantallas/s07_agenda/dia.dart, pantallas/s07_agenda/mes.dart,
//   pantallas/s08_listas/listas.dart, pantallas/s10_cuenta/rutinas.dart,
//   services/haptics.dart, services/keyboard_guard.dart, state/app_controller.dart,
//   paquete provider
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../s00_lenguaje_visual/escala.dart';
import 'package:provider/provider.dart';

import '../../models/task.dart';
import '../../models/user_profile.dart';
import '../../services/haptics.dart';
import '../../services/keyboard_guard.dart';
import '../../state/app_controller.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';
import 'dia.dart';
import '../s02_escribir/barra.dart' show kFloatingBarClearance;
import 'mes.dart';
import '../s10_cuenta/rutinas.dart';
import '../s00_lenguaje_visual/componentes.dart';
import '../flujos.dart';
import '../s08_listas/listas.dart';

const _weekdayNames = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

/// Calendario: el mes en semanas que se desplazan en vertical y, al tocar un
/// día, su línea de tiempo completa. Tocar un espacio vacío crea a esa hora y
/// las rutinas se pueden modificar desde aquí.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.onCreateAt, this.creatingAt, this.openDay, this.onAdd});

  /// El «+» de la semana y del día: abre la barra para escribir.
  final VoidCallback? onAdd;

  /// Pide abrir un día desde fuera (por ejemplo, «Ver» en el reposo).
  final ValueListenable<DayRequest?>? openDay;

  /// Hora en la que se está creando una actividad, para señalarla en la rejilla.
  final ValueListenable<DateTime?>? creatingAt;

  /// Abre la creación con esa fecha y hora.
  final ValueChanged<DateTime> onCreateAt;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

/// Un día que hay que abrir en la Agenda, con lo que se debe resaltar.
class DayRequest {
  const DayRequest(this.day, {this.focusId, this.unmarked = false});

  final DateTime day;
  final String? focusId;
  final bool unmarked;
}

class _CalendarScreenState extends State<CalendarScreen> {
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
  void didUpdateWidget(CalendarScreen old) {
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
    final result = await showRangeEditor(context, range: EditableRange.from(routine.timeRange, name: routine.name));
    if (result == null || !mounted) return;
    final range = result.range;
    final saved = await controller.updateRoutine(
      index,
      result.delete || range == null
          ? null
          : FixedRoutine(name: range.name.trim().isEmpty ? routine.name : range.name.trim(), timeRange: range.toRange()),
    );
    if (mounted) AppFlows.showResult(context, saved);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final day = _day;
    final add = widget.onAdd;
    return Stack(
      children: [
        Positioned.fill(child: _views(context, controller, day)),
        // `.plus`: en la semana y en el día (en el mes se toca un día).
        if (add != null && (day != null || _week))
          Positioned(
            right: context.px(16),
            bottom: context.px(6) + MediaQuery.paddingOf(context).bottom,
            child: _PlusButton(onTap: add),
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
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(animation), child: child),
          ),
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

  /// El mes y la semana comparten pantalla: solo cambian el título y lo que va
  /// debajo de los botones.
  Widget _overview(BuildContext context, AppController controller) {
    final duration = AppMotion.duration(context, const Duration(milliseconds: 260));
    final today = _dayOf(controller.now);
    Widget swap(Widget child) => AnimatedSwitcher(
      duration: duration,
      layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
      child: child,
    );
    return Column(
      children: [
        SizedBox(
          height: math.max(52, context.px(34)),
          child: swap(_week ? KeyedSubtree(key: const ValueKey('week-header'), child: _weekHeader(context)) : KeyedSubtree(key: const ValueKey('month-header'), child: _monthHeader(context, today))),
        ),
        _controls(controller),
        Expanded(
          child: swap(
            _week
                ? KeyedSubtree(
                    key: const ValueKey('calendar-week'),
                    child: _WeekView(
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
              child: AnimatedSwitcher(
                duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
                child: _Titles(key: ValueKey('month-title-${month.year}-${month.month}'), title: '${name[0].toUpperCase()}${name.substring(1)}', line: '${month.year}'),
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
          Expanded(child: _Titles(titleKey: const ValueKey('week-title'), title: 'Semana del ${_weekStart.day} al ${end.day}', line: '${month[0].toUpperCase()}${month.substring(1)} ${end.year}')),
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
                  _Segmented(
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
                  _Pill(key: const ValueKey('agenda-today'), label: 'Hoy', solid: true, onTap: () => _open(controller.now)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _Pill(
          key: const ValueKey('agenda-lists'),
          label: 'Listas',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ListsScreen())),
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
              if (day != today) _Pill(label: 'Hoy', solid: true, onTap: () => _open(controller.now)),
            ],
          ),
        ),
        if (!_untimedOpen || hiddenUntimed <= 0) ...[
          if (untimed.isNotEmpty) SizedBox(height: context.px(10)),
          for (final task in untimed.take(_untimedVisible))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: _UntimedTile(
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
                          child: _UntimedTile(
                            task: task,
                            onOpen: () => AppFlows.openTask(context, task),
                            onToggle: () => AppFlows.toggleComplete(context, task),
                          ),
                        ),
                    ],
                  )
                : _DayGridView(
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

/// Rejilla de 24 horas de un día; empieza mostrando desde las 7.
class _DayGridView extends StatefulWidget {
  const _DayGridView({
    super.key,
    required this.day,
    required this.tasks,
    required this.creatingAt,
    required this.onCreateAt,
    required this.onOpenRoutine,
    this.focusId,
    this.showUnmarked = false,
  });

  final String? focusId;
  final bool showUnmarked;
  final DateTime day;
  final List<Task> tasks;
  final ValueListenable<DateTime?>? creatingAt;
  final ValueChanged<DateTime> onCreateAt;
  final ValueChanged<RoutineBlock> onOpenRoutine;

  @override
  State<_DayGridView> createState() => _DayGridViewState();
}

class _DayGridViewState extends State<_DayGridView> {
  late final _scroll = ScrollController(initialScrollOffset: _initial());

  /// Empieza en las 7, o una hora antes de lo que se viene a ver.
  double _initial() {
    for (final task in widget.tasks) {
      final start = task.scheduledStart;
      if (widget.focusId != null && task.id == widget.focusId && start != null) return ((start.hour - 1).clamp(0, 18)) * DayGrid.hourHeight;
    }
    return 7 * DayGrid.hourHeight;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    return ListView(
      key: const ValueKey('page-title-Calendario'),
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(12, 6, 16, kFloatingBarClearance + MediaQuery.paddingOf(context).bottom),
      children: [
        ValueListenableBuilder<DateTime?>(
          valueListenable: widget.creatingAt ?? const _NoSlot(),
          builder: (context, creatingAt, _) => DayGrid(
            day: widget.day,
            tasks: widget.tasks,
            now: controller.now,
            routines: controller.routinesOn(widget.day),
            creatingAt: creatingAt,
            onOpen: (task) => AppFlows.openTask(context, task),
            onCreateAt: widget.onCreateAt,
            onOpenRoutine: widget.onOpenRoutine,
            focusId: widget.focusId,
            showUnmarked: widget.showUnmarked,
          ),
        ),
      ],
    );
  }
}

/// Tarjeta delgada de una actividad sin hora, para no quitarle sitio a la rejilla.
class _UntimedTile extends StatelessWidget {
  const _UntimedTile({required this.task, required this.onOpen, required this.onToggle});

  final Task task;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = task.isEvent ? AppColors.electricBlue : AppColors.leafDeep;
    return MoodyCard(
      key: ValueKey('untimed-${task.id}'),
      depth: 0,
      color: moody.surfaceSunken,
      padding: EdgeInsets.zero,
      onTap: onOpen,
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            const SizedBox(width: 10),
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(
                  color: task.isCompleted ? moody.textMuted : moody.textPrimary,
                  fontSize: context.px(8.9),
                  decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            if (!task.isEvent)
              IconButton(
                key: ValueKey('untimed-check-${task.id}'),
                tooltip: task.isCompleted ? 'Marcar como pendiente' : 'Completar',
                visualDensity: VisualDensity.compact,
                onPressed: onToggle,
                icon: Icon(
                  task.isCompleted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: task.isCompleted ? AppColors.leafDeep : moody.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NoSlot extends ValueListenable<DateTime?> {
  const _NoSlot();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  DateTime? get value => null;
}

/// «1 de 3 hechas» o el mes y el año.
String _daySubtitle(AppController controller, DateTime day, String month) {
  final tasks = controller.tasksOn(day).where((task) => !task.isNote).toList();
  if (tasks.isEmpty) return '${month[0].toUpperCase()}${month.substring(1)} ${day.year}';
  final done = tasks.where((task) => task.isCompleted).length;
  return '$done de ${tasks.length} hechas';
}

/// `.plus`: el botón redondo para crear desde la Agenda.
class _PlusButton extends StatelessWidget {
  const _PlusButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final size = context.px(36);
    return Semantics(
      button: true,
      label: 'Crear',
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // El azul del degradado de arriba.
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF5C9BFF), Color(0xFF2D7CFF)]),
          // Sin brillo: solo una sombra pequeña que lo separa del fondo.
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: moody.isDark ? .4 : .14), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
          key: const ValueKey('agenda-add'),
          customBorder: const CircleBorder(),
          onTap: () {
            Haptics.selection();
            onTap();
          },
          child: SizedBox(width: size, height: size, child: Icon(Icons.add_rounded, color: Colors.white, size: context.px(20))),
          ),
        ),
      ),
    );
  }
}

/// El título grande de la Agenda y su línea pequeña.
class _Titles extends StatelessWidget {
  const _Titles({super.key, required this.title, required this.line, this.titleKey});

  final String title;
  final String line;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, key: titleKey, maxLines: 1, style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(19), fontWeight: FontWeight.w800)),
        Text(line, style: AppText.caption.copyWith(color: Colors.white)),
      ],
    ),
  );
}

/// Mes | Semana.
class _Segmented extends StatelessWidget {
  const _Segmented({required this.week, required this.onChanged});

  final bool week;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget part(String label, bool on, VoidCallback tap, Key key) => GestureDetector(
      key: key,
      onTap: tap,
      child: AnimatedContainer(
        duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(color: !on ? Colors.transparent : (context.moody.isDark ? Colors.white.withValues(alpha: .92) : const Color(0xFF10141C)), borderRadius: BorderRadius.circular(99)),
        child: Text(label, style: AppText.pill.copyWith(fontSize: context.px(8.5), color: context.moody.isDark ? (on ? const Color(0xFF10141C) : Colors.white.withValues(alpha: .85)) : (on ? Colors.white : context.moody.textSecondary))),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      // La luz solo llega al título: en claro los controles son blancos.
      decoration: BoxDecoration(
        color: context.moody.isDark ? Colors.white.withValues(alpha: .18) : Superficie.de(context),
        borderRadius: BorderRadius.circular(99),
        boxShadow: Superficie.sombra(context),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          part('Mes', !week, () => onChanged(false), const ValueKey('agenda-month')),
          part('Semana', week, () => onChanged(true), const ValueKey('agenda-week')),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.label, required this.onTap, this.solid = false});

  final String label;
  final VoidCallback onTap;
  final bool solid;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    // En claro, blanca con sombra suave; en oscuro, de vidrio.
    decoration: BoxDecoration(
      color: solid || !context.moody.isDark ? Colors.white : Colors.white.withValues(alpha: .18),
      borderRadius: BorderRadius.circular(99),
      border: context.moody.isDark ? Border.all(color: Colors.white.withValues(alpha: solid ? 1 : .35)) : null,
      boxShadow: Superficie.sombra(context),
    ),
    child: Material(
    type: MaterialType.transparency,
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: () {
        Haptics.selection();
        onTap();
      },
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: solid ? 18 : 13, vertical: 7),
        child: Text(label, style: AppText.pill.copyWith(fontSize: context.px(8.5), color: solid || !context.moody.isDark ? const Color(0xFF10141C) : Colors.white)),
      ),
    ),
  ));
}

/// La semana: una fila por día con sus actividades; hoy resaltado.
class _WeekView extends StatelessWidget {
  const _WeekView({
    required this.today,
    required this.start,
    required this.itemsFor,
    required this.onOpenDay,
    required this.onOpenItem,
    required this.onToggle,
  });

  final ValueChanged<AgendaItem> onOpenItem;

  /// Marca (o desmarca) una tarea desde su bolita.
  final ValueChanged<String> onToggle;

  final DateTime today;
  final DateTime start;
  final List<AgendaItem> Function(DateTime day) itemsFor;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return ListView(
      padding: EdgeInsets.fromLTRB(context.px(11), context.px(2), context.px(11), context.px(44) + MediaQuery.paddingOf(context).bottom),
      children: [
        for (var i = 0; i < 7; i++) _dayRow(context, moody, DateTime(start.year, start.month, start.day + i)),
      ],
    );
  }

  /// `.wd`: el día a la izquierda y sus actividades; hoy resaltado y lo
  /// pasado tenue.
  Widget _dayRow(BuildContext context, MoodyColors moody, DateTime day) {
    // Las rutinas van en el mes y en el día; en la semana, no (AG2).
    final items = itemsFor(day).where((item) => item.kind != AgendaKind.routine).toList();
    final isToday = day == today;
    final past = day.isBefore(today);
    return Padding(
      padding: EdgeInsets.only(bottom: context.px(3)),
      child: DecoratedBox(
          decoration: BoxDecoration(
            color: isToday ? Superficie.de(context) : null,
            borderRadius: BorderRadius.circular(context.px(12)),
            boxShadow: isToday ? Superficie.sombra(context) : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('week-day-${day.month}-${day.day}'),
              borderRadius: BorderRadius.circular(context.px(12)),
              onTap: () => onOpenDay(day),
              child: Padding(
                padding: context.pad(4, 5, 4, 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: context.px(34),
                      child: Opacity(opacity: past ? .55 : 1, child: Column(
                        children: [
                          Text(
                            TaskLabels.weekdaysShort[day.weekday - 1].toUpperCase(),
                            style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9)),
                          ),
                          Text(
                            '${day.day}',
                            style: AppText.headline.copyWith(color: isToday ? AppColors.leafDeep : moody.textPrimary, fontSize: context.px(14), fontWeight: FontWeight.w700, height: 1.1),
                          ),
                        ],
                      )),
                    ),
                    SizedBox(width: context.px(8)),
                    Expanded(
                      child: items.isEmpty
                          ? Text('Libre', style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10)))
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (i, item) in items.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : context.px(3)), child: Opacity(opacity: past && !item.late ? .55 : 1, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onOpenItem(item), child: _WeekItem(item: item, onToggle: onToggle)))),
                              ],
                            ),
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

/// `.it`: la raya de su categoría, la hora (sobre naranja si está atrasada), el icono de su
/// tipo (calendario o ✓), el título y, en las tareas, la bolita para marcarla.
class _WeekItem extends StatelessWidget {
  const _WeekItem({required this.item, required this.onToggle});

  final AgendaItem item;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final event = item.kind == AgendaKind.event;
    final id = item.id;
    final style = AppText.caption.copyWith(
      color: moody.textPrimary,
      fontWeight: FontWeight.w700,
      fontSize: context.px(10),
      decoration: item.done ? TextDecoration.lineThrough : null,
    );
    return AgendaCard(
      key: id == null ? null : ValueKey('week-item-$id'),
      item: item,
      radius: context.px(6),
      bar: context.px(2.5),
      padding: EdgeInsets.fromLTRB(context.px(8), context.px(3), context.px(event ? 7 : 0), context.px(3)),
      child: Row(
        children: [
          if (item.late) ...[
            LateTag(text: item.start == null ? '' : shortClock(item.start!), style: style, mark: true),
            SizedBox(width: context.px(5)),
          ] else if (item.start != null) ...[
            Text(shortClock(item.start!), style: style.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
            SizedBox(width: context.px(5)),
          ],
          Icon(
            event ? Icons.calendar_today_rounded : Icons.check_rounded,
            size: context.px(event ? 9.5 : 11),
            color: agendaColor(context, item),
            semanticLabel: event ? 'Evento' : 'Tarea',
          ),
          SizedBox(width: context.px(4)),
          Expanded(child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
          if (!event)
            InkResponse(
              key: id == null ? null : ValueKey('week-check-$id'),
              radius: context.px(13),
              onTap: id == null ? null : () => onToggle(id),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: context.px(8)),
                child: AgendaMark(item: item, size: context.px(13)),
              ),
            ),
        ],
      ),
    );
  }
}

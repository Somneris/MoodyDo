// Qué hace: 1 · Moody en reposo: saludo (R0), «¿Qué tal dormiste?» y la energía de
//   inicio (R1, R2), el texto grande (R3–R9) con «Ver» y los avisos abajo
//   (AV1–AV7).
// Usado por: pantallas/principal/pantallas/pantalla_principal.dart
// Depende de: algoritmo/recomendar_al_planificar.dart,
//   comun/componentes/botones_y_tarjetas.dart, comun/componentes/esfera_moody.dart,
//   comun/componentes/sesion_con_moody.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/tema.dart,
//   comun/navegacion/abrir_sesion_con_moody.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart, estado/preferencias_del_dispositivo.dart,
//   modelos/actividad.dart, modelos/registro_diario.dart,
//   pantallas/completar/pantallas/lista_de_atrasadas.dart,
//   pantallas/crear/componentes/barra_de_crear.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/listas/pantallas/notas.dart, pantallas/moody/componentes/avisos.dart,
//   pantallas/moody/componentes/caritas_como_dormiste.dart,
//   pantallas/moody/componentes/titular.dart, servicios/formato_de_hora.dart,
//   servicios/sonidos.dart, servicios/vibracion.dart, paquete provider
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../crear/componentes/campos_y_selectores.dart' show formatDuration;
import '../../../comun/componentes/sesion_con_moody.dart';
import '../../../algoritmo/recomendar_al_planificar.dart';
import '../../completar/pantallas/lista_de_atrasadas.dart';

import '../../cuenta/pantallas/editar_preferencias.dart' show openSleepEditor;
import 'package:provider/provider.dart';

import '../../../modelos/registro_diario.dart';
import '../../../modelos/actividad.dart';
import '../../../servicios/sonidos.dart';
import '../../../servicios/vibracion.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../estado/preferencias_del_dispositivo.dart';
import '../../../comun/diseno/tema.dart';
import '../../crear/componentes/barra_de_crear.dart' show kFloatingBarClearance;
import '../../../comun/navegacion/abrir_sesion_con_moody.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/componentes/esfera_moody.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart' show TaskLabels;
import '../../../comun/navegacion/flujos.dart';
import '../../listas/pantallas/notas.dart';
import '../componentes/titular.dart';
import '../componentes/avisos.dart';
import '../componentes/caritas_como_dormiste.dart';

/// Pendientes o minutos planificados desde los que el día se considera lleno.
const kBusyCount = 5;
const kBusyMinutes = 360;

/// Margen para marcar a tiempo después de que algo termina.
const kOnTimeWindow = Duration(hours: 1);

/// Cuánto dura el saludo al abrir la app.
const kGreetingDuration = Duration(seconds: 3);

/// El saludo según la hora: días desde las 3:00, tardes desde las 12:00 y
/// noches desde las 19:00.
String greetingFor(DateTime now, String? name) {
  final h = now.hour;
  final part = h >= 3 && h < 12
      ? 'Buenos días'
      : h >= 12 && h < 19
      ? 'Buenas tardes'
      : 'Buenas noches';
  final who = name?.trim() ?? '';
  return who.isEmpty ? part : '$part, $who';
}

class MoodyScreen extends StatefulWidget {
  const MoodyScreen({super.key, this.todayListKey, this.pendingListKey, required this.onCreateAt, this.creatingAt, this.onOpenDay, this.onTone, this.onWide});

  /// La luz baja más: hay texto blanco hasta abajo (cómo dormiste).
  final ValueChanged<bool>? onWide;

  /// Destinos de las animaciones al crear (el texto grande y los avisos).
  final GlobalKey? todayListKey;
  final GlobalKey? pendingListKey;

  /// Se conservan para la misma firma del contenedor.
  final ValueChanged<DateTime> onCreateAt;
  final ValueListenable<DateTime?>? creatingAt;

  /// Abre ese día en la Agenda, resaltando una actividad o lo sin marcar.
  final void Function(DateTime day, {String? focusId, bool unmarked})? onOpenDay;

  /// El tono del día, para la luz de arriba.
  final ValueChanged<StageTone>? onTone;

  @override
  State<MoodyScreen> createState() => _MoodyScreenState();
}

class _MoodyScreenState extends State<MoodyScreen> with WidgetsBindingObserver {
  DateTime? _greetUntil;
  Timer? _greetTimer;

  /// Tras responder cómo dormiste: 0 muestra la energía, 1 el ánimo.
  int? _intro;
  double _introEnergy = 0;
  final List<Timer> _introTimers = [];

  /// Avisos ocultos con «Ahora no» (por día) o ya respondidos.
  final Set<String> _hidden = {};

  /// Confirmación breve que reemplaza a un aviso respondido.
  String? _confirmation;
  Timer? _confirmTimer;

  int _page = 0;
  StageTone? _lastTone;
  bool? _lastWide;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _greet();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // El saludo aparece cada vez que se abre la app.
    if (state == AppLifecycleState.resumed) _greet();
  }

  void _greet() {
    _greetTimer?.cancel();
    setState(() => _greetUntil = DateTime.now().add(kGreetingDuration));
    _greetTimer = Timer(kGreetingDuration, () {
      if (mounted) setState(() => _greetUntil = null);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _greetTimer?.cancel();
    _loadedTimer?.cancel();
    _confirmTimer?.cancel();
    for (final timer in _introTimers) {
      timer.cancel();
    }
    super.dispose();
  }

  Future<void> _answerSleep(AppController controller, DailyMood mood, double energy) async {
    Haptics.selection();
    final result = await controller.saveDailyCheckIn(energy: energy, mood: mood);
    if (!mounted) return;
    if (!result.ok) {
      AppFlows.showResult(context, result);
      return;
    }
    Haptics.success();
    unawaited(Sounds.play(AppSound.accept));
    _playIntro(energy);
  }

  Future<void> _skipSleep(AppController controller) async {
    final result = await controller.skipDailyCheckIn();
    if (!mounted) return;
    if (!result.ok) AppFlows.showResult(context, result);
  }

  /// Cuánto se ve «Datos cargados».
  static const _loadedFor = Duration(milliseconds: 1800);
  Timer? _loadedTimer;

  /// R2: la energía de inicio y, a mitad de la línea de tiempo, el ánimo.
  void _playIntro(double energy) {
    setState(() {
      _intro = 0;
      _introEnergy = energy;
    });
    _introTimers
      ..add(
        Timer(const Duration(milliseconds: 2800), () {
          if (mounted) setState(() => _intro = 1);
        }),
      )
      ..add(
        Timer(const Duration(milliseconds: 5200), () {
          if (mounted) setState(() => _intro = null);
        }),
      );
  }

  /// AV4: la recomendación, para aceptarla o mantener la hora.
  Future<void> _showBetter(Task task, PlanOption better, String when) async {
    final current = TimeFormat.clock(task.scheduledStart!);
    final accepted = await showSessionQuestion<bool>(
      context,
      eyebrow: task.title,
      message: 'Te recomiendo $when',
      detail: better.reason,
      work: task,
      options: [
        SessionOption('better-accept', 'Pasarla a $when', true, icon: Icons.eco_rounded, recommended: true),
        SessionOption('better-keep', 'Mantener las $current', false, icon: Icons.schedule_rounded),
      ],
    );
    if (accepted == null || !mounted) return;
    if (!accepted) {
      unawaited(context.read<AppController>().keepOwnTime(task));
      return _confirm('Mantuviste las $current.', 'AV4-${task.id}');
    }
    final result = await context.read<AppController>().applyPlanOption(task, better);
    if (!mounted) return;
    if (!result.ok) return AppFlows.showResult(context, result);
    _confirm('Listo: ${task.title} quedó para $when.', 'AV4-${task.id}');
  }

  void _confirm(String text, String hide) {
    setState(() {
      _hidden.add(hide);
      _confirmation = text;
    });
    _confirmTimer?.cancel();
    _confirmTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _confirmation = null);
    });
  }

  static DateTime _dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

  static DateTime _endOf(Task task) => task.scheduledEnd ?? task.scheduledStart!.add(Duration(minutes: task.durationMinutes ?? 0));

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    context.select<DevicePreferences, bool>((prefs) => prefs.use24Hours);
    final now = controller.now;
    final today = _dayOf(now);
    final todayKey = DailyLog.keyFor(now);
    final open = controller.todayTasks.where((task) => task.isActive && !task.isNote).toList();
    final done = controller.completedToday.length;
    final timed = open.where((task) => task.scheduledStart != null && !task.allDay).toList()..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
    final passed = timed.where((task) => !_endOf(task).isAfter(now)).toList();
    final running = timed.where((task) => !task.scheduledStart!.isAfter(now) && _endOf(task).isAfter(now)).toList();
    final upcoming = timed.where((task) => task.scheduledStart!.isAfter(now)).toList();
    final untimed = open.where((task) => task.scheduledStart == null || task.allDay).toList();
    final pastDue = controller.tasks.where((task) => controller.isPastDue(task) && !task.isNote).toList();
    final tomorrowDay = DateTime(now.year, now.month, now.day + 1);
    final tomorrow = controller.tasksOn(tomorrowDay).where((task) => task.isActive && !task.isNote).toList();
    final plannedMinutes = open.fold<int>(0, (sum, task) => sum + (task.durationMinutes ?? 0));
    final name = controller.displayName;

    void openToday({String? focusId, bool unmarked = false}) => widget.onOpenDay?.call(today, focusId: focusId, unmarked: unmarked);
    String tomorrowLine() {
      if (tomorrow.isEmpty) return 'Mañana también está libre.';
      return 'Mañana tienes ${tomorrow.length} ${tomorrow.length == 1 ? 'actividad' : 'actividades'}.';
    }

    // Algo que está pasando ahora manda sobre la hora de dormir.
    final running0 = running.firstOrNull;

    // El texto grande, en orden de prioridad.
    final HomeHeadline head;
    if (!controller.isLoaded) {
      head = const HomeHeadline(
        'loading',
        [TextSpan(text: 'Revisando tu agenda…')],
        tone: StageTone.blue,
        orb: OrbMood.think,
      );
    } else if (controller.loadingAccountData) {
      head = const HomeHeadline(
        'account-loading',
        [TextSpan(text: 'Estoy cargando tu información')],
        tiny: 'Espera un momento.',
        tone: StageTone.blue,
        orb: OrbMood.think,
      );
    } else if (controller.accountDataUnavailable) {
      head = const HomeHeadline(
        'account-offline',
        [TextSpan(text: 'Todavía no pude cargar tu información')],
        tiny: 'Conéctate a internet y la traigo.',
        tone: StageTone.orange,
        orb: OrbMood.alert,
      );
    } else if (controller.accountDataLoaded) {
      _loadedTimer ??= Timer(_loadedFor, controller.dismissAccountDataLoaded);
      head = const HomeHeadline(
        'account-loaded',
        [TextSpan(text: 'Datos cargados')],
        tone: StageTone.green,
        orb: OrbMood.done,
        timer: true,
      );
    } else if (running0 == null && controller.inSleepTime) {
      final gone = controller.goneToSleep;
      head = HomeHeadline(
        gone ? 'asleep' : 'bedtime',
        [TextSpan(text: gone ? 'Descansa, mañana seguimos' : 'Deberías estar durmiendo')],
        tiny: gone ? null : 'Dormir bien es lo que te da energía para mañana.',
        see: gone ? 'Ya me desperté' : 'Ver qué hago',
        onSee: gone ? controller.wakeUp : () => AppFlows.askExhausted(context),
        tone: StageTone.purple,
      );
    } else if (controller.needsDailyCheckIn) {
      head = const HomeHeadline(
        'sleep',
        [TextSpan(text: '¿Qué tal dormiste?')],
        tone: StageTone.blue,
        orb: OrbMood.ask,
      );
    } else if (_intro != null) {
      head = HomeHeadline(
        'intro-$_intro',
        _intro == 0 ? [const TextSpan(text: 'Hoy empiezas con\n'), TextSpan(text: '${_introEnergy.round()} % de energía')] : const [TextSpan(text: '¡Dale con toda!')],
        tone: StageTone.green,
        orb: OrbMood.energy,
        timer: true,
      );
    } else if (running.isNotEmpty) {
      final task = running.first;
      head = HomeHeadline(
        'now-${task.id}',
        [const TextSpan(text: 'Ahora tienes '), _ref(task)],
        see: 'Ver',
        onSee: () => openToday(focusId: task.id),
      );
    } else if (controller.goneToSleep) {
      head = HomeHeadline(
        'asleep',
        const [TextSpan(text: 'Descansa, mañana seguimos')],
        see: 'Seguir despierto',
        onSee: controller.wakeUp,
        tone: StageTone.purple,
      );
    } else if (controller.exhausted) {
      final movable = controller.movableToday.length;
      head = HomeHeadline(
        'exhausted-$movable',
        const [TextSpan(text: 'Trata de terminar por hoy')],
        tiny: movable == 0 ? 'Te queda muy poca energía. Ve a descansar.' : 'Te queda muy poca energía. Te propongo que revisemos lo pendiente para otro día y que descanses.',
        see: 'Ver qué hago',
        onSee: () => AppFlows.askExhausted(context),
        tone: StageTone.red,
        orb: OrbMood.alert,
      );
    } else if (open.length >= kBusyCount || plannedMinutes >= kBusyMinutes) {
      head = HomeHeadline(
        'busy-${open.length}',
        [const TextSpan(text: 'Hoy tienes '), _refText('${open.length} cosas'), const TextSpan(text: ' por hacer')],
        see: 'Ver el día',
        onSee: openToday,
      );
    } else if (upcoming.isNotEmpty) {
      final task = upcoming.first;
      head = HomeHeadline(
        'next-${task.id}',
        [const TextSpan(text: 'A las '), _refText(TimeFormat.clock(task.scheduledStart!)), const TextSpan(text: ' tienes '), _ref(task)],
        see: 'Ver',
        onSee: () => openToday(focusId: task.id),
      );
    } else if (untimed.isNotEmpty) {
      final task = untimed.first;
      head = HomeHeadline(
        'left-${task.id}',
        [const TextSpan(text: 'Hoy te queda '), _ref(task)],
        see: 'Ver',
        onSee: () => openToday(focusId: task.id),
      );
    } else if (passed.isNotEmpty) {
      head = HomeHeadline(
        'unmarked-${passed.length}',
        [const TextSpan(text: 'Te quedó sin marcar '), passed.length == 1 ? _ref(passed.single) : _refText('${passed.length} cosas')],
        see: 'Ver lo que falta',
        onSee: () => openToday(unmarked: true),
        tone: StageTone.orange,
        orb: OrbMood.alert,
      );
    } else if (done > 0) {
      head = HomeHeadline(
        'done',
        const [TextSpan(text: 'Completaste todo lo de hoy')],
        tiny: tomorrowLine(),
        see: 'Ver mañana',
        onSee: () => widget.onOpenDay?.call(tomorrowDay),
        tone: StageTone.green,
        orb: OrbMood.done,
      );
    } else {
      head = HomeHeadline(
        'free',
        const [TextSpan(text: 'Hoy no tienes nada planificado')],
        tiny: tomorrowLine(),
        see: 'Ver mañana',
        onSee: () => widget.onOpenDay?.call(tomorrowDay),
        tone: StageTone.green,
      );
    }
    final wide = head.id == 'sleep';
    if (_lastWide != wide) {
      _lastWide = wide;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onWide?.call(wide));
    }
    if (_lastTone != head.tone) {
      _lastTone = head.tone;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onTone?.call(head.tone));
    }

    // Los avisos, en orden: primero los importantes.
    final notices = <HomeNotice>[];
    if (controller.isLoaded && !controller.needsDailyCheckIn && !head.id.startsWith('account')) {
      if (pastDue.isNotEmpty) {
        final oldest = pastDue.map((task) => task.scheduledDate ?? task.deadline ?? now).reduce((a, b) => a.isBefore(b) ? a : b);
        final days = today.difference(_dayOf(oldest)).inDays;
        notices.add(
          HomeNotice(
            'AV1',
            important: true,
            text: [
              const TextSpan(text: 'Tienes '),
              TextSpan(
                text: '${pastDue.length} ${pastDue.length == 1 ? 'actividad' : 'actividades'}',
                style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFFF8A1F)),
              ),
              TextSpan(text: pastDue.length == 1 ? ' atrasada' : ' atrasadas'),
              TextSpan(text: days > 1 ? '. La más antigua lleva $days días.' : '.'),
            ],
            actions: [NoticeAction('Resolver atrasadas', NoticeActionStyle.warn, () => resolveOverdueList(context), key: 'notice-overdue')],
          ),
        );
      }
      for (final task in passed.take(2)) {
        final since = now.difference(_endOf(task));
        // R7 ya lo dice el texto grande; el aviso no lo repite.
        if (head.id.startsWith('unmarked') && passed.length == 1) break;
        if (since < kOnTimeWindow) {
          final left = (kOnTimeWindow - since).inMinutes;
          notices.add(
            HomeNotice(
              'AV2a-${task.id}',
              important: true,
              text: [
                _ref(task, onBand: false),
                TextSpan(text: ' terminó a las ${TimeFormat.clock(_endOf(task))}. Si ya la hiciste, márcala para saber cómo te fue.'),
              ],
              actions: [NoticeAction('Marcar', task.isEvent ? NoticeActionStyle.info : NoticeActionStyle.good, () => AppFlows.complete(context, task), key: 'notice-mark')],
              small: 'Quedan $left min para marcarla a tiempo',
            ),
          );
        } else {
          notices.add(
            HomeNotice(
              'AV2b-${task.id}',
              important: true,
              text: [
                _ref(task, onBand: false),
                TextSpan(text: ' sigue sin marcar desde las ${TimeFormat.clock(_endOf(task))}. ¿La hiciste?'),
              ],
              actions: [
                NoticeAction('Sí, márcala', task.isEvent ? NoticeActionStyle.info : NoticeActionStyle.good, () => AppFlows.complete(context, task), key: 'notice-mark'),
                NoticeAction('No la hice', NoticeActionStyle.plain, () => AppFlows.reschedule(context, task)),
              ],
            ),
          );
        }
      }
      final tired = controller.lowEnergyOffer;
      if (tired != null && !_hidden.contains('AV3-$todayKey')) {
        final energy = controller.displayedEnergy ?? 0;
        notices.add(
          HomeNotice(
            'AV3',
            important: true,
            text: [
              TextSpan(text: 'Te queda poca energía (${energy.round()} %) y aún tienes '),
              TextSpan(
                text: '${open.length} ${open.length == 1 ? 'actividad' : 'actividades'}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const TextSpan(text: ' hoy. ¿Cómo estás?'),
            ],
            actions: [
              NoticeAction('Bien, sigo', NoticeActionStyle.good, () async {
                await controller.markLowEnergyOffered();
                _confirm('Perfecto, seguimos. No te lo vuelvo a preguntar hoy.', 'AV3-$todayKey');
              }),
              NoticeAction('Cansado', NoticeActionStyle.warn, () => AppFlows.lowEnergyPlan(context), key: 'av3-tired'),
            ],
          ),
        );
      }
      // AV4: una tarea a la que la persona le puso la hora tiene un lugar
      // claramente mejor. Solo las de los próximos 7 días y como mucho un
      // aviso; «Mantener» no vuelve a preguntar por esa tarea.
      final limit = today.add(const Duration(days: 7));
      final mine = controller.tasks
          .where(
            (task) =>
                task.isActive &&
                !task.isNote &&
                !task.isEvent &&
                !task.generatedByAlgorithm &&
                task.scheduledStart != null &&
                task.scheduledStart!.isAfter(now) &&
                task.scheduledStart!.isBefore(limit) &&
                !_hidden.contains('AV4-${task.id}'),
          )
          .take(4);
      for (final task in mine) {
        final better = controller.betterSlotFor(task);
        final slot = better?.slot;
        if (slot == null) continue;
        final day = _dayOf(slot.start) == today
            ? 'hoy'
            : _dayOf(slot.start) == tomorrowDay
            ? 'mañana'
            : 'el ${TaskLabels.day(slot.start).toLowerCase()}';
        notices.add(
          HomeNotice(
            'AV4-${task.id}',
            text: [
              TextSpan(text: 'Elegiste las ${TimeFormat.clock(task.scheduledStart!)} para '),
              _ref(task, onBand: false),
              TextSpan(text: '. Te recomiendo $day a las ${TimeFormat.clock(slot.start)}${better!.reason.isEmpty ? '' : ': ${better.reason[0].toLowerCase()}${better.reason.substring(1)}'}'),
            ],
            actions: [
              NoticeAction('Ver la recomendación', NoticeActionStyle.info, () => _showBetter(task, better, '$day a las ${TimeFormat.clock(slot.start)}'), key: 'notice-better'),
              NoticeAction('Mantener', NoticeActionStyle.text, () {
                unawaited(controller.keepOwnTime(task));
                _confirm('Mantuviste las ${TimeFormat.clock(task.scheduledStart!)}.', 'AV4-${task.id}');
              }),
            ],
          ),
        );
        break;
      }
      final notes = controller.notes;
      final free = controller.freeMinutesToday;
      if (notes.isNotEmpty && now.hour < 21 && !_hidden.contains('AV5-$todayKey')) {
        notices.add(
          HomeNotice(
            'AV5',
            text: [
              const TextSpan(text: 'Tienes '),
              TextSpan(
                text: '${notes.length} ${notes.length == 1 ? 'nota' : 'notas'}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              TextSpan(text: free >= 30 ? ' y hoy te quedan ${formatDuration(free)} libres. ¿Planificamos una?' : ' sin fecha. ¿Planificamos una?'),
            ],
            actions: [
              NoticeAction('Ver mis notas', NoticeActionStyle.plain, () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotesScreen())), key: 'notice-notes'),
              NoticeAction('Ahora no', NoticeActionStyle.text, () => setState(() => _hidden.add('AV5-$todayKey'))),
            ],
          ),
        );
      }
      // AV6: planificó 3 veces o más en su horario de sueño en 14 días.
      if (controller.showSleepNotice) {
        notices.add(
          HomeNotice(
            'AV6',
            text: [
              const TextSpan(text: 'Estas semanas planificaste '),
              TextSpan(text: '${controller.sleepPlansRecent} veces', style: const TextStyle(fontWeight: FontWeight.w800)),
              const TextSpan(text: ' en tu horario de sueño. ¿Cambiaron tus horas de dormir?'),
            ],
            actions: [
              NoticeAction('Revisar mi sueño', NoticeActionStyle.plain, () => openSleepEditor(context), key: 'notice-sleep'),
              NoticeAction('Así está bien', NoticeActionStyle.text, controller.dismissSleepNotice, key: 'notice-sleep-dismiss'),
            ],
          ),
        );
      }
      // El texto grande ya lo dice cuando hoy está libre o todo está hecho.
      if (open.isEmpty && tomorrow.isNotEmpty && head.tiny == null && !head.id.startsWith('intro') && !_hidden.contains('AV7-$todayKey')) {
        final first = tomorrow.where((task) => task.scheduledStart != null).toList()..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
        notices.add(
          HomeNotice(
            'AV7',
            text: [
              const TextSpan(text: 'Mañana tienes '),
              TextSpan(
                text: '${tomorrow.length} ${tomorrow.length == 1 ? 'actividad' : 'actividades'}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              TextSpan(text: first.isEmpty ? '.' : '; la primera, a las ${TimeFormat.clock(first.first.scheduledStart!)}.'),
            ],
            actions: [
              NoticeAction('Ver mañana', NoticeActionStyle.plain, () => widget.onOpenDay?.call(tomorrowDay), key: 'home-tomorrow'),
              NoticeAction('Ahora no', NoticeActionStyle.text, () => setState(() => _hidden.add('AV7-$todayKey'))),
            ],
          ),
        );
      }
    }
    if (_page >= notices.length && notices.isNotEmpty) _page = 0;

    final greeting = _greetUntil != null && controller.isLoaded && _intro == null && !head.id.startsWith('account') ? greetingFor(now, name) : null;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 520));

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('home-scroll-view'),
                padding: context.pad(22, 6, 22, 12),
                child: Column(
                  children: [
                    Semantics(
                      label: 'Moody',
                      child: Hero(
                        tag: moodyOrbTag,
                        child: MoodyOrb(key: const ValueKey('home-leaf'), mood: head.orb, size: context.px(72), onBand: !context.moody.isDark),
                      ),
                    ),
                    AnimatedSize(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      child: AnimatedSwitcher(
                        duration: duration,
                        child: greeting == null
                            ? const SizedBox(width: double.infinity)
                            : Padding(
                                key: const ValueKey('home-greeting'),
                                padding: EdgeInsets.only(top: context.px(8)),
                                child: Text(
                                  greeting,
                                  textAlign: TextAlign.center,
                                  style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .86), fontSize: context.px(12)),
                                ),
                              ),
                      ),
                    ),
                    SizedBox(height: context.px(4)),
                    KeyedSubtree(
                      key: widget.todayListKey,
                      child: RollingHeadline(head: head),
                    ),
                    if (head.tiny != null)
                      Padding(
                        padding: EdgeInsets.only(top: context.px(3)),
                        child: Text(
                          head.tiny!,
                          textAlign: TextAlign.center,
                          style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .82), fontSize: context.px(10.5)),
                        ),
                      ),
                    if (head.timer) TimerLine(key: ValueKey(head.id.startsWith('intro') ? 'timer-intro' : 'timer-${head.id}'), duration: head.id.startsWith('intro') ? const Duration(milliseconds: 5200) : _loadedFor),
                    if (head.see != null)
                      Padding(
                        padding: EdgeInsets.only(top: context.px(11)),
                        child: GlassButton(key: const ValueKey('home-see'), label: head.see!, onTap: head.onSee),
                      ),
                    if (head.id == 'sleep') ...[
                      SizedBox(height: context.px(14)),
                      SleepFaces(onAnswer: (mood, energy) => _answerSleep(controller, mood, energy)),
                      TextButton(
                        key: const ValueKey('check-in-skip'),
                        onPressed: () => _skipSleep(controller),
                        child: Text(
                          'Omitir hoy (empiezo con 100 %)',
                          style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .8), fontSize: context.px(10)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            KeyedSubtree(
              key: widget.pendingListKey,
              child: AnimatedSwitcher(
                duration: AppMotion.duration(context, const Duration(milliseconds: 300)),
                child: _confirmation != null
                    ? NoticeCard(
                        key: const ValueKey('notice-confirmation'),
                        notice: HomeNotice('ok', text: [TextSpan(text: _confirmation)], good: true),
                      )
                    : notices.isEmpty
                    ? const SizedBox(key: ValueKey('no-notices'), width: double.infinity)
                    : NoticeReel(key: const ValueKey('notices'), notices: notices, page: _page, onPage: (page) => setState(() => _page = page)),
              ),
            ),
            SizedBox(height: kFloatingBarClearance - 18 + MediaQuery.paddingOf(context).bottom),
          ],
        ),
      ),
    );
  }

  /// Referencia a una actividad: azul crema, subrayada y con su icono.
  InlineSpan _ref(Task task, {bool onBand = true}) => WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: ActivityRef(text: task.title, event: task.isEvent, onBand: onBand, style: onBand ? _headlineStyle : _noticeStyle(context)),
  );

  TextStyle get _headlineStyle => headlineStyleOf(context);

  TextStyle _noticeStyle(BuildContext context) => AppText.body.copyWith(fontSize: context.px(11.5), height: 1.35, fontWeight: FontWeight.w800);

  InlineSpan _refText(String text) => WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: ActivityRef(text: text, style: _headlineStyle),
  );
}

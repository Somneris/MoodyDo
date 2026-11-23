// Qué hace: 1 · Moody en reposo: saludo (R0), «¿Qué tal dormiste?» y la energía de
//   inicio (R1, R2), el texto grande (R3–R9) con «Ver» y los avisos abajo
//   (AV1–AV7).
// Usado por: pantallas/s00_lenguaje_visual/marco.dart
// Depende de: algorithm/energy_curve.dart, algorithm/plan_advisor.dart,
//   models/daily_log.dart, models/task.dart, pantallas/flujos.dart,
//   pantallas/s00_lenguaje_visual/componentes.dart,
//   pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/esfera.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/movimiento.dart,
//   pantallas/s00_lenguaje_visual/sesion.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s02_escribir/barra.dart,
//   pantallas/s02_escribir/campos.dart, pantallas/s06_marcar/atrasadas.dart,
//   pantallas/s08_listas/notas.dart, pantallas/s10_cuenta/preferencias.dart,
//   services/haptics.dart, services/time_format.dart, state/app_controller.dart,
//   state/device_preferences.dart, paquete provider
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../s02_escribir/campos.dart' show formatDuration;
import '../s00_lenguaje_visual/sesion.dart';
import '../../algorithm/plan_advisor.dart';
import '../s06_marcar/atrasadas.dart';

import '../s10_cuenta/preferencias.dart' show openSleepEditor;
import 'package:provider/provider.dart';

import '../../algorithm/energy_curve.dart';
import '../../models/daily_log.dart';
import '../../models/task.dart';
import '../../services/haptics.dart';
import '../../services/time_format.dart';
import '../../state/app_controller.dart';
import '../../state/device_preferences.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s02_escribir/barra.dart' show kFloatingBarClearance;
import '../s00_lenguaje_visual/luz.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/movimiento.dart' show MotionScope;
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/esfera.dart';
import '../s00_lenguaje_visual/componentes.dart' show TaskLabels;
import '../flujos.dart';
import '../s08_listas/notas.dart';

/// Pendientes o minutos planificados desde los que el día se considera lleno.
const kBusyCount = 5;
const kBusyMinutes = 360;

/// Margen para marcar a tiempo después de que algo termina.
const kOnTimeWindow = Duration(hours: 1);

/// Cuánto dura el saludo al abrir la app.
const kGreetingDuration = Duration(seconds: 10);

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

/// R1 · Las caritas de «¿Qué tal dormiste?»: fijan la energía de partida.
const kWakeFaces = [
  ('wake-great', DailyMood.great, EnergyCurve.morningGreat, Icons.sentiment_very_satisfied_rounded, AppColors.electricBlue, 'Superbién'),
  ('wake-normal', DailyMood.neutral, EnergyCurve.morningNormal, Icons.sentiment_satisfied_rounded, AppColors.leafDeep, 'Normal'),
  ('wake-tired', DailyMood.tired, EnergyCurve.morningTired, Icons.bedtime_rounded, kWakeTired, 'Cansado'),
];

const kWakeTired = Color(0xFFC9752E);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.todayListKey, this.pendingListKey, required this.onCreateAt, this.creatingAt, this.onOpenDay, this.onTone});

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
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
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
    _playIntro(energy);
  }

  Future<void> _skipSleep(AppController controller) async {
    final result = await controller.skipDailyCheckIn();
    if (!mounted) return;
    if (!result.ok) AppFlows.showResult(context, result);
  }

  /// R2: la energía de inicio y, a mitad de la línea de tiempo, el ánimo.
  void _playIntro(double energy) {
    setState(() {
      _intro = 0;
      _introEnergy = energy;
    });
    _introTimers
      ..add(
        Timer(const Duration(milliseconds: 1500), () {
          if (mounted) setState(() => _intro = 1);
        }),
      )
      ..add(
        Timer(const Duration(milliseconds: 3000), () {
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
        SessionOption('better-accept', 'Pasarla a $when', true, icon: Icons.auto_awesome_rounded, recommended: true),
        SessionOption('better-keep', 'Mantener las $current', false, icon: Icons.schedule_rounded),
      ],
    );
    if (accepted == null || !mounted) return;
    if (!accepted) return _confirm('Mantuviste las $current.', 'AV4-${task.id}');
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

    // El texto grande, en orden de prioridad.
    final _Headline head;
    if (!controller.isLoaded) {
      head = const _Headline(
        'loading',
        [TextSpan(text: 'Revisando tu agenda…')],
        tone: StageTone.blue,
        orb: OrbMood.think,
      );
    } else if (controller.needsDailyCheckIn) {
      head = const _Headline(
        'sleep',
        [TextSpan(text: '¿Qué tal dormiste?')],
        tone: StageTone.blue,
        orb: OrbMood.ask,
      );
    } else if (_intro != null) {
      head = _Headline(
        'intro-$_intro',
        _intro == 0 ? [const TextSpan(text: 'Hoy empiezas con\n'), TextSpan(text: '${_introEnergy.round()} % de energía')] : const [TextSpan(text: '¡Dale con toda!')],
        tone: StageTone.green,
        orb: OrbMood.energy,
        timer: true,
      );
    } else if (running.isNotEmpty) {
      final task = running.first;
      head = _Headline(
        'now-${task.id}',
        [const TextSpan(text: 'Ahora tienes '), _ref(task)],
        see: 'Ver',
        onSee: () => openToday(focusId: task.id),
      );
    } else if (open.length >= kBusyCount || plannedMinutes >= kBusyMinutes) {
      head = _Headline(
        'busy-${open.length}',
        [const TextSpan(text: 'Hoy tienes '), _refText('${open.length} cosas'), const TextSpan(text: ' por hacer')],
        see: 'Ver el día',
        onSee: openToday,
      );
    } else if (upcoming.isNotEmpty) {
      final task = upcoming.first;
      head = _Headline(
        'next-${task.id}',
        [const TextSpan(text: 'A las '), _refText(TimeFormat.clock(task.scheduledStart!)), const TextSpan(text: ' tienes '), _ref(task)],
        see: 'Ver',
        onSee: () => openToday(focusId: task.id),
      );
    } else if (untimed.isNotEmpty) {
      final task = untimed.first;
      head = _Headline(
        'left-${task.id}',
        [const TextSpan(text: 'Hoy te queda '), _ref(task)],
        see: 'Ver',
        onSee: () => openToday(focusId: task.id),
      );
    } else if (passed.isNotEmpty) {
      head = _Headline(
        'unmarked-${passed.length}',
        [const TextSpan(text: 'Te quedó sin marcar '), passed.length == 1 ? _ref(passed.single) : _refText('${passed.length} cosas')],
        see: 'Ver lo que falta',
        onSee: () => openToday(unmarked: true),
        tone: StageTone.orange,
        orb: OrbMood.alert,
      );
    } else if (done > 0) {
      head = _Headline(
        'done',
        const [TextSpan(text: 'Completaste todo lo de hoy')],
        tiny: tomorrowLine(),
        see: 'Ver mañana',
        onSee: () => widget.onOpenDay?.call(tomorrowDay),
        tone: StageTone.green,
        orb: OrbMood.done,
      );
    } else {
      head = _Headline(
        'free',
        const [TextSpan(text: 'Hoy no tienes nada planificado')],
        tiny: tomorrowLine(),
        see: 'Ver mañana',
        onSee: () => widget.onOpenDay?.call(tomorrowDay),
        tone: StageTone.green,
      );
    }
    if (_lastTone != head.tone) {
      _lastTone = head.tone;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onTone?.call(head.tone));
    }

    // Los avisos, en orden: primero los importantes.
    final notices = <_Notice>[];
    if (controller.isLoaded && !controller.needsDailyCheckIn) {
      if (pastDue.isNotEmpty) {
        final oldest = pastDue.map((task) => task.scheduledDate ?? task.deadline ?? now).reduce((a, b) => a.isBefore(b) ? a : b);
        final days = today.difference(_dayOf(oldest)).inDays;
        notices.add(
          _Notice(
            'AV1',
            important: true,
            text: [
              const TextSpan(text: 'Tienes '),
              TextSpan(
                text: '${pastDue.length} ${pastDue.length == 1 ? 'actividad atrasada' : 'actividades atrasadas'}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              TextSpan(text: days > 1 ? '. La más antigua lleva $days días.' : '.'),
            ],
            actions: [_Action('Resolver atrasadas', _ActionStyle.warn, () => resolveOverdueList(context), key: 'notice-overdue')],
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
            _Notice(
              'AV2a-${task.id}',
              important: true,
              text: [
                _ref(task, onBand: false),
                TextSpan(text: ' terminó a las ${TimeFormat.clock(_endOf(task))}. Si ya la hiciste, márcala para saber cómo te fue.'),
              ],
              actions: [_Action('Marcar', _ActionStyle.good, () => AppFlows.complete(context, task), key: 'notice-mark')],
              small: 'Quedan $left min para marcarla a tiempo',
            ),
          );
        } else {
          notices.add(
            _Notice(
              'AV2b-${task.id}',
              important: true,
              text: [
                _ref(task, onBand: false),
                TextSpan(text: ' sigue sin marcar desde las ${TimeFormat.clock(_endOf(task))}. ¿La hiciste?'),
              ],
              actions: [
                _Action('Sí, márcala', _ActionStyle.good, () => AppFlows.complete(context, task), key: 'notice-mark'),
                _Action('No la hice', _ActionStyle.plain, () => AppFlows.reschedule(context, task)),
              ],
            ),
          );
        }
      }
      final tired = controller.lowEnergyOffer;
      if (tired != null && !_hidden.contains('AV3-$todayKey')) {
        final energy = controller.displayedEnergy ?? 0;
        notices.add(
          _Notice(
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
              _Action('Bien, sigo', _ActionStyle.good, () async {
                await controller.markLowEnergyOffered();
                _confirm('Perfecto, seguimos. No te lo vuelvo a preguntar hoy.', 'AV3-$todayKey');
              }),
              _Action('Cansado', _ActionStyle.warn, () => AppFlows.lowEnergyPlan(context), key: 'av3-tired'),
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
          _Notice(
            'AV4-${task.id}',
            text: [
              TextSpan(text: 'Elegiste las ${TimeFormat.clock(task.scheduledStart!)} para '),
              _ref(task, onBand: false),
              TextSpan(text: '. Te recomiendo $day a las ${TimeFormat.clock(slot.start)}${better!.reason.isEmpty ? '' : ': ${better.reason[0].toLowerCase()}${better.reason.substring(1)}'}'),
            ],
            actions: [
              _Action('Ver la recomendación', _ActionStyle.good, () => _showBetter(task, better, '$day a las ${TimeFormat.clock(slot.start)}'), key: 'notice-better'),
              _Action('Mantener', _ActionStyle.text, () => _confirm('Mantuviste las ${TimeFormat.clock(task.scheduledStart!)}.', 'AV4-${task.id}')),
            ],
          ),
        );
        break;
      }
      final notes = controller.notes;
      final free = controller.freeMinutesToday;
      if (notes.isNotEmpty && now.hour < 21 && !_hidden.contains('AV5-$todayKey')) {
        notices.add(
          _Notice(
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
              _Action('Ver mis notas', _ActionStyle.plain, () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotesScreen())), key: 'notice-notes'),
              _Action('Ahora no', _ActionStyle.text, () => setState(() => _hidden.add('AV5-$todayKey'))),
            ],
          ),
        );
      }
      // AV6: planificó 3 veces o más en su horario de sueño en 14 días.
      if (controller.showSleepNotice) {
        notices.add(
          _Notice(
            'AV6',
            text: [
              const TextSpan(text: 'Estas semanas planificaste '),
              TextSpan(text: '${controller.sleepPlansRecent} veces', style: const TextStyle(fontWeight: FontWeight.w800)),
              const TextSpan(text: ' en tu horario de sueño. ¿Cambiaron tus horas de dormir?'),
            ],
            actions: [
              _Action('Revisar mi sueño', _ActionStyle.plain, () => openSleepEditor(context), key: 'notice-sleep'),
              _Action('Así está bien', _ActionStyle.text, controller.dismissSleepNotice, key: 'notice-sleep-dismiss'),
            ],
          ),
        );
      }
      if (open.isEmpty && tomorrow.isNotEmpty && !head.id.startsWith('intro')) {
        final first = tomorrow.where((task) => task.scheduledStart != null).toList()..sort((a, b) => a.scheduledStart!.compareTo(b.scheduledStart!));
        notices.add(
          _Notice(
            'AV7',
            text: [
              const TextSpan(text: 'Mañana tienes '),
              TextSpan(
                text: '${tomorrow.length} ${tomorrow.length == 1 ? 'actividad' : 'actividades'}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              TextSpan(text: first.isEmpty ? '.' : '; la primera, a las ${TimeFormat.clock(first.first.scheduledStart!)}.'),
            ],
            actions: [_Action('Ver mañana', _ActionStyle.plain, () => widget.onOpenDay?.call(tomorrowDay), key: 'home-tomorrow')],
          ),
        );
      }
    }
    if (_page >= notices.length && notices.isNotEmpty) _page = 0;

    final greeting = _greetUntil != null && controller.isLoaded && _intro == null ? greetingFor(now, name) : null;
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
                      child: MoodyOrb(key: const ValueKey('home-leaf'), mood: head.orb, size: context.px(72), onBand: !context.moody.isDark),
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
                      child: _RollingHeadline(head: head),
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
                    if (head.timer) _TimerLine(key: ValueKey('timer-${head.id}')),
                    if (head.see != null)
                      Padding(
                        padding: EdgeInsets.only(top: context.px(11)),
                        child: _GlassButton(key: const ValueKey('home-see'), label: head.see!, onTap: head.onSee),
                      ),
                    if (head.id == 'sleep') ...[
                      SizedBox(height: context.px(14)),
                      _SleepFaces(onAnswer: (mood, energy) => _answerSleep(controller, mood, energy)),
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
                    ? _NoticeCard(
                        key: const ValueKey('notice-confirmation'),
                        notice: _Notice('ok', text: [TextSpan(text: _confirmation)], good: true),
                      )
                    : notices.isEmpty
                    ? const SizedBox(key: ValueKey('no-notices'), width: double.infinity)
                    : _Carousel(key: const ValueKey('notices'), notices: notices, page: _page, onPage: (page) => setState(() => _page = page)),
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
    child: _Ref(text: task.title, event: task.isEvent, onBand: onBand, style: onBand ? _headlineStyle : _noticeStyle(context)),
  );

  TextStyle get _headlineStyle => _headlineStyleOf(context);

  TextStyle _noticeStyle(BuildContext context) => AppText.body.copyWith(fontSize: context.px(11.5), height: 1.35, fontWeight: FontWeight.w800);

  InlineSpan _refText(String text) => WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: _Ref(text: text, style: _headlineStyle),
  );
}

class _Headline {
  const _Headline(this.id, this.spans, {this.tiny, this.see, this.onSee, this.tone = StageTone.blue, this.orb = OrbMood.rest, this.timer = false});

  final String id;
  final List<InlineSpan> spans;
  final String? tiny;
  final String? see;
  final VoidCallback? onSee;
  final StageTone tone;
  final OrbMood orb;
  final bool timer;
}

/// El texto grande. Cuando cambia, el viejo sube como una rueda y entra el nuevo.
class _RollingHeadline extends StatelessWidget {
  const _RollingHeadline({required this.head});

  final _Headline head;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: AppMotion.duration(context, const Duration(milliseconds: 520)),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (current, previous) => Stack(alignment: Alignment.center, children: [...previous, ?current]),
    transitionBuilder: (child, animation) {
      final incoming = child.key == ValueKey(head.id);
      final slide = Tween<Offset>(begin: Offset(0, incoming ? .6 : -.6), end: Offset.zero).animate(animation);
      return ClipRect(
        child: SlideTransition(
          position: slide,
          child: FadeTransition(opacity: animation, child: child),
        ),
      );
    },
    child: Text.rich(
      TextSpan(children: head.spans),
      key: ValueKey(head.id),
      textAlign: TextAlign.center,
      style: _headlineStyleOf(context).copyWith(color: Colors.white),
    ),
  );
}

class _Ref extends StatelessWidget {
  const _Ref({required this.text, required this.style, this.event, this.onBand = true});

  final String text;
  final TextStyle style;

  /// `true` evento, `false` tarea, `null` sin icono (horas, cantidades).
  final bool? event;
  final bool onBand;

  @override
  Widget build(BuildContext context) {
    final dark = context.moody.isDark;
    final color = onBand ? (dark ? const Color(0xFF9FC3FF) : const Color(0xFFC9DEFF)) : (dark ? const Color(0xFF8FB8FF) : const Color(0xFF1650C9));
    // En una sola línea, como `.ref` del artifact; si no cabe, se achica.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (event != null)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Icon(event! ? Icons.calendar_today_rounded : Icons.check_rounded, size: (style.fontSize ?? 16) * .72, color: color),
            ),
          Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: style.copyWith(
              color: color,
              decoration: TextDecoration.underline,
              decorationColor: color.withValues(alpha: .55),
              decorationThickness: 1.6,
              shadows: onBand ? [Shadow(color: color.withValues(alpha: .55), blurRadius: 12)] : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: .2),
    shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: .35))),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap == null
          ? null
          : () {
              Haptics.selection();
              onTap!();
            },
      child: Padding(
        padding: context.pad(16, 6, 16, 6),
        child: Text(
          label,
          style: AppText.pill.copyWith(color: Colors.white, fontSize: context.px(11.5)),
        ),
      ),
    ),
  );
}

/// La línea de tiempo corta de R2 (se agota en 3 s).
class _TimerLine extends StatelessWidget {
  const _TimerLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: context.px(14)),
    child: SizedBox(
      width: context.px(110),
      height: 3,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: AppMotion.duration(context, const Duration(seconds: 3)),
        builder: (context, v, _) => ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Stack(
            children: [
              Container(color: Colors.white.withValues(alpha: .3)),
              FractionallySizedBox(
                widthFactor: v,
                child: Container(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// «¿Qué tal dormiste?»: tres caritas que flotan.
class _SleepFaces extends StatelessWidget {
  const _SleepFaces({required this.onAnswer});

  final void Function(DailyMood mood, double energy) onAnswer;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final (i, (key, mood, energy, icon, _, label)) in kWakeFaces.indexed)
        Flexible(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.px(7)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: _FloatingFace(key: ValueKey(key), icon: icon, label: label, phase: i / 3, onTap: () => onAnswer(mood, energy)),
            ),
          ),
        ),
    ],
  );
}

class _FloatingFace extends StatefulWidget {
  const _FloatingFace({super.key, required this.icon, required this.label, required this.phase, required this.onTap});

  final IconData icon;
  final String label;
  final double phase;
  final VoidCallback onTap;

  @override
  State<_FloatingFace> createState() => _FloatingFaceState();
}

class _FloatingFaceState extends State<_FloatingFace> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !TickerMode.valuesOf(context).enabled) return;
    if (!_float.isAnimating) _float.repeat(reverse: true);
    _float.value = widget.phase;
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: widget.onTap,
    radius: 40,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _float,
          builder: (context, child) => Transform.translate(offset: Offset(0, -4 * Curves.easeInOut.transform(_float.value)), child: child),
          child: Container(
            width: context.px(44),
            height: context.px(44),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: .22),
              border: Border.all(color: Colors.white.withValues(alpha: .35)),
            ),
            child: Icon(widget.icon, color: Colors.white, size: context.px(24)),
          ),
        ),
        SizedBox(height: context.px(4)),
        Text(
          widget.label,
          style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: context.px(10)),
        ),
      ],
    ),
  );
}

enum _ActionStyle { good, warn, plain, text }

class _Action {
  const _Action(this.label, this.style, this.onTap, {this.key});

  final String label;
  final _ActionStyle style;
  final VoidCallback onTap;
  final String? key;
}

class _Notice {
  const _Notice(this.id, {required this.text, this.actions = const [], this.important = false, this.small, this.good = false});

  final String id;
  final List<InlineSpan> text;
  final List<_Action> actions;
  final bool important;
  final String? small;
  final bool good;
}

/// Los avisos en un carrusel en bucle con puntos; los importantes, naranjas.
/// Se desliza con el dedo; cada aviso toma su propia altura.
class _Carousel extends StatelessWidget {
  const _Carousel({super.key, required this.notices, required this.page, required this.onPage});

  final List<_Notice> notices;
  final int page;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final loop = notices.length > 1;
    final current = notices[page % notices.length];
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: !loop
          ? null
          : (details) {
              final v = details.primaryVelocity ?? 0;
              if (v.abs() < 120) return;
              Haptics.selection();
              onPage((page + (v < 0 ? 1 : -1)) % notices.length);
            },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: AnimatedSwitcher(
              duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(begin: const Offset(.08, 0), end: Offset.zero).animate(animation),
                  child: child,
                ),
              ),
              child: _NoticeCard(key: ValueKey('notice-${current.id}'), notice: current),
            ),
          ),
          if (loop)
            Padding(
              padding: EdgeInsets.only(top: context.px(7)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < notices.length; i++)
                    GestureDetector(
                      onTap: () => onPage(i),
                      child: AnimatedContainer(
                        duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                        margin: EdgeInsets.symmetric(horizontal: context.px(2.5)),
                        width: context.px(i == page ? 14 : 5),
                        height: context.px(5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: notices[i].important ? AppColors.amber.withValues(alpha: i == page ? 1 : .8) : moody.textMuted.withValues(alpha: i == page ? 1 : .45),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Un aviso (`.slot`). En oscuro, gris casi negro con su luz; en claro,
/// blanco, con su luz y flotando.
class _NoticeCard extends StatelessWidget {
  const _NoticeCard({super.key, required this.notice});

  final _Notice notice;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final glow = notice.good
        ? AppColors.leaf
        : notice.important
        ? const Color(0xFFEE8516)
        : AppColors.electricBlue;
    final card = Container(
      margin: EdgeInsets.symmetric(horizontal: context.px(14)),
      padding: context.pad(11, 11, 11, 9),
      decoration: BoxDecoration(
        color: Superficie.de(context),
        borderRadius: BorderRadius.circular(context.px(18)),
        border: notice.important ? Border.all(color: AppColors.amber.withValues(alpha: .45)) : (moody.isDark ? Border.all(color: Colors.white.withValues(alpha: .07)) : null),
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: notice.important ? .55 : .35),
            blurRadius: context.px(28),
            spreadRadius: -context.px(10),
            offset: Offset(0, context.px(10)),
          ),
          if (!moody.isDark) BoxShadow(color: const Color(0xFF10141C).withValues(alpha: .08), blurRadius: context.px(8), offset: Offset(0, context.px(2))),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.px(220)),
            child: Text.rich(
              TextSpan(children: notice.text),
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11.5), height: 1.4),
            ),
          ),
          if (notice.actions.isNotEmpty) ...[
            SizedBox(height: context.px(7)),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: context.px(6),
              runSpacing: context.px(6),
              children: [for (final action in notice.actions) _NoticeButton(action: action)],
            ),
          ],
          if (notice.small != null)
            Padding(
              padding: EdgeInsets.only(top: context.px(7)),
              child: Text(
                notice.small!,
                style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w700, fontSize: context.px(9.5)),
              ),
            ),
        ],
      ),
    );
    return moody.isDark ? card : _Floating(child: card);
  }
}

/// Sube y baja 3 px, como respirando (`floaty` del artifact).
class _Floating extends StatefulWidget {
  const _Floating({required this.child});

  final Widget child;

  @override
  State<_Floating> createState() => _FloatingState();
}

class _FloatingState extends State<_Floating> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionScope.ambientOf(context)) {
      if (!_float.isAnimating) _float.repeat(reverse: true);
    } else {
      _float.stop();
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _float,
    builder: (context, child) => Transform.translate(offset: Offset(0, -context.px(3) * Curves.easeInOut.transform(_float.value)), child: child),
    child: widget.child,
  );
}

class _NoticeButton extends StatelessWidget {
  const _NoticeButton({required this.action});

  final _Action action;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final (Color fg, Color? border) = switch (action.style) {
      _ActionStyle.good => (AppColors.leafDeep, AppColors.leaf.withValues(alpha: .5)),
      _ActionStyle.warn => (moody.isDark ? AppColors.amber : const Color(0xFFC46A00), AppColors.amber.withValues(alpha: .5)),
      _ActionStyle.plain => (moody.textPrimary, moody.stroke),
      _ActionStyle.text => (moody.textSecondary, null),
    };
    return Material(
      color: action.style == _ActionStyle.text ? Colors.transparent : Superficie.fondo(context),
      shape: StadiumBorder(side: border == null ? BorderSide.none : BorderSide(color: border)),
      child: InkWell(
        key: action.key == null ? null : ValueKey<String>(action.key!),
        customBorder: const StadiumBorder(),
        onTap: () {
          Haptics.selection();
          action.onTap();
        },
        child: Padding(
          padding: context.pad(13, 7, 13, 7),
          child: Text(
            action.label,
            style: AppText.pill.copyWith(color: fg, fontSize: context.px(11)),
          ),
        ),
      ),
    );
  }
}

/// El titular del reposo (`.headline`: 21 px, interlineado 1,22).
TextStyle _headlineStyleOf(BuildContext context) => AppText.headline.copyWith(fontSize: context.px(21), height: 1.22, fontWeight: FontWeight.w800);

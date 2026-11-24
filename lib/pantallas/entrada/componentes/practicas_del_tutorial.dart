// Qué hace: 13 · Las prácticas del tutorial: escribir, variables, nota, hora,
//   completar y progreso.
// Usado por: pantallas/entrada/pantallas/tutorial.dart
// Depende de: comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/emoji.dart, comun/componentes/ruedas_de_hora.dart,
//   comun/diseno/escala.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, modelos/actividad.dart,
//   pantallas/completar/pantallas/hoja_como_te_fue.dart,
//   pantallas/crear/componentes/campos_y_selectores.dart,
//   pantallas/progreso/componentes/indicadores_principales.dart,
//   servicios/formato_de_hora.dart, servicios/interprete_de_texto.dart,
//   servicios/sonidos.dart, servicios/vibracion.dart
import '../../../comun/componentes/emoji.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/componentes/ruedas_de_hora.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';
import '../../../modelos/actividad.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../servicios/interprete_de_texto.dart';
import '../../../servicios/sonidos.dart';
import '../../../servicios/vibracion.dart';
import '../../completar/pantallas/hoja_como_te_fue.dart' show FloatingFace, kCompletionFaces;
import '../../crear/componentes/campos_y_selectores.dart' show SatisfactionLevel;
import '../../progreso/componentes/indicadores_principales.dart' show SideIndicator;

const _example = 'Estudiar mañana a las 9';

Widget _chip(BuildContext context, IconData icon, String text, Color color, {bool on = true}) => AnimatedOpacity(
  duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
  opacity: on ? 1 : .3,
  child: Container(
    padding: context.pad(8, 4, 8, 4),
    decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(99)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: context.px(11), color: color),
        SizedBox(width: context.px(4)),
        Flexible(child: Text(text, style: AppText.pill.copyWith(color: color, fontSize: context.px(10.5)))),
      ],
    ),
  ),
);

/// 1 · Escribir: lo entendido se va encendiendo.
class WritePractice extends StatefulWidget {
  const WritePractice({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<WritePractice> createState() => _WritePracticeState();
}

class _WritePracticeState extends State<WritePractice> {
  final _field = TextEditingController();
  final _interpreter = InputInterpreterService();
  Timer? _typing;

  @override
  void dispose() {
    _typing?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _read() {
    setState(() {});
    final task = _interpreter.interpretWithParts(_field.text.trim().isEmpty ? ' ' : _field.text).task;
    if (task.title.trim().length >= 3 && (task.scheduledDate != null || task.scheduledHour != null)) widget.onDone();
  }

  /// Letra por letra, para verlo sin escribir.
  void _write() {
    _typing?.cancel();
    if (MediaQuery.disableAnimationsOf(context)) {
      _field.text = _example;
      _read();
      return;
    }
    var i = 0;
    _typing = Timer.periodic(const Duration(milliseconds: 55), (timer) {
      i++;
      _field.value = TextEditingValue(
        text: _example.substring(0, i),
        selection: TextSelection.collapsed(offset: i),
      );
      if (i == _example.length) timer.cancel();
      _read();
    });
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final task = _interpreter.interpretWithParts(_field.text.trim().isEmpty ? ' ' : _field.text).task;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          task.title.trim().isEmpty ? 'Nueva actividad' : task.title,
          textAlign: TextAlign.center,
          style: AppText.headline.copyWith(color: task.title.trim().isEmpty ? moody.textMuted : moody.textPrimary, fontSize: context.px(17)),
        ),
        SizedBox(height: context.px(8)),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: context.px(6),
          runSpacing: context.px(6),
          children: [
            _chip(context, Icons.calendar_today_rounded, task.scheduledDate == null ? 'día' : TaskLabels.day(task.scheduledDate!), AppColors.electricBlue, on: task.scheduledDate != null),
            _chip(context, Icons.schedule_rounded, task.scheduledHour == null ? 'hora' : TimeFormat.parts(task.scheduledHour!, task.scheduledMinute ?? 0), AppColors.leafDeep, on: task.scheduledHour != null),
          ],
        ),
        SizedBox(height: context.px(14)),
        TextField(
          key: const ValueKey('tutorial-field'),
          controller: _field,
          onChanged: (_) => _read(),
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: '¿Qué quieres guardar?'),
        ),
        MoodyButton.link(key: const ValueKey('tutorial-write'), label: 'Escríbelo por mí', onPressed: _write),
      ],
    );
  }
}

/// 2 · Las tres variables.
class FieldsPractice extends StatefulWidget {
  const FieldsPractice({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<FieldsPractice> createState() => _FieldsPracticeState();
}

class _FieldsPracticeState extends State<FieldsPractice> {
  int? _open = 0;
  String? _category;
  int? _importance;
  SatisfactionLevel? _feeling;

  void _set(VoidCallback change) {
    Haptics.selection();
    setState(() {
      change();
      _open = _category == null
          ? 0
          : _importance == null
          ? 1
          : _feeling == null
          ? 2
          : null;
    });
    if (_open == null) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final circles = [
      (Icons.sell_rounded, _category == null ? null : TaskLabels.categoryColor(_category)),
      (Icons.flag_rounded, _importance == null ? null : AppColors.priority(_importance)),
      (_feeling?.icon ?? Icons.sentiment_satisfied_alt_rounded, _feeling?.color),
    ];
    Widget option(String key, String text, IconData icon, Color color, VoidCallback onTap) => Material(
      color: moody.surfaceSunken,
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        key: ValueKey(key),
        borderRadius: BorderRadius.circular(99),
        onTap: () => _set(onTap),
        child: Padding(
          padding: context.pad(9, 6, 9, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MoodyEmoji(icon, size: context.px(15), color: color),
              SizedBox(width: context.px(4)),
              Flexible(child: Text(text, style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: context.px(10.5)))),
            ],
          ),
        ),
      ),
    );
    final options = switch (_open) {
      0 => [
        for (final name in const ['Estudio', 'Trabajo', 'Ocio y recreación']) option('tutorial-category-$name', name, TaskLabels.categoryIcon(name), TaskLabels.categoryColor(name), () => _category = name),
      ],
      1 => [
        for (final level in const [3, 2, 1]) option('tutorial-importance-$level', TaskLabels.priority(level), Icons.flag_rounded, AppColors.priority(level), () => _importance = level),
      ],
      2 => [
        for (final level in SatisfactionLevel.values) option('tutorial-feeling-${level.name}', level.label, level.icon, level.color, () => _feeling = level),
      ],
      _ => const <Widget>[],
    };
    return Column(
      children: [
        Text('Estudiar', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(17))),
        SizedBox(height: context.px(6)),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: context.px(6),
          children: [_chip(context, Icons.calendar_today_rounded, 'Mañana', AppColors.electricBlue), _chip(context, Icons.schedule_rounded, TimeFormat.parts(9, 0), AppColors.leafDeep)],
        ),
        SizedBox(height: context.px(12)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (i, (icon, color)) in circles.indexed)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: context.px(5)),
                child: InkResponse(
                  key: ValueKey('tutorial-circle-$i'),
                  onTap: () => setState(() => _open = i),
                  child: AnimatedContainer(
                    duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
                    width: context.px(34),
                    height: context.px(34),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color?.withValues(alpha: .2),
                      border: Border.all(color: _open == i ? AppColors.electricBlue : (color ?? moody.textMuted), width: _open == i ? 2 : 1.3),
                    ),
                    alignment: Alignment.center,
                      child: color == null ? Icon(icon, size: context.px(17), color: moody.textMuted) : MoodyEmoji(icon, size: context.px(19), color: color),
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: context.px(12)),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 240)),
          child: Wrap(alignment: WrapAlignment.center, spacing: context.px(6), runSpacing: context.px(6), children: options),
        ),
      ],
    );
  }
}

/// 3 · La nota de cada hueco, pilar por pilar.
class ScorePractice extends StatefulWidget {
  const ScorePractice({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<ScorePractice> createState() => _ScorePracticeState();
}

class _ScorePracticeState extends State<ScorePractice> {
  bool _scored = false;

  static const _options = [('Mañana temprano', 8.4, 'Tu franja, con energía alta y el día libre'), ('Mañana por la tarde', 6.9, 'Buena energía, pero después de una clase'), ('Mañana por la noche', 4.8, 'Te quedaría poca energía')];

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (name, score, why)) in _options.indexed)
          Padding(
            padding: EdgeInsets.only(bottom: context.px(9)),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: _scored ? 1 : 0),
              duration: AppMotion.duration(context, Duration(milliseconds: 700 + 250 * i)),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) {
                final color = i == 0 && t > .95 ? AppColors.leaf : AppColors.electricBlue;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(name, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(11.5))),
                        ),
                        Text(t == 0 ? '—' : (score * t).toStringAsFixed(1).replaceAll('.', ','), style: AppText.headline.copyWith(color: color, fontSize: context.px(14))),
                      ],
                    ),
                    SizedBox(height: context.px(3)),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(value: score / 10 * t, minHeight: context.px(7), color: color, backgroundColor: moody.textPrimary.withValues(alpha: .07)),
                    ),
                    if (t > .6)
                      Padding(
                        padding: EdgeInsets.only(top: context.px(2)),
                        child: Text(why, style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(9.5))),
                      ),
                  ],
                );
              },
            ),
          ),
        MoodyButton.secondary(
          key: const ValueKey('tutorial-score'),
          label: 'Calificar',
          onPressed: _scored
              ? null
              : () {
                  setState(() => _scored = true);
                  widget.onDone();
                },
        ),
        Padding(
          padding: EdgeInsets.only(top: context.px(8)),
          child: Text(
            'Miro tu energía, la importancia, lo que hay antes y después, la carga del día y tu historial.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5)),
          ),
        ),
      ],
    );
  }
}

/// 4 · Elegir la recomendación y la hora.
class PlanPractice extends StatefulWidget {
  const PlanPractice({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<PlanPractice> createState() => _PlanPracticeState();
}

class _PlanPracticeState extends State<PlanPractice> {
  bool _chosen = false;
  bool _saved = false;
  int _minute = 9 * 60;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final green = moody.isDark ? const Color(0xFF33D69A) : const Color(0xFF0B9A64);
    if (_saved) {
      return Column(
        key: const ValueKey('tutorial-saved'),
        children: [
          Icon(Icons.check_circle_rounded, color: green, size: context.px(44)),
          SizedBox(height: context.px(6)),
          Text(
            'Estudiar quedó para mañana a las ${TimeFormat.clockMinutes(_minute)}',
            textAlign: TextAlign.center,
            style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(15)),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Color.alphaBlend(AppColors.leaf.withValues(alpha: .12), MoodySurface.card(context)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.px(14)),
            side: BorderSide(color: green, width: 1.5),
          ),
          child: InkWell(
            key: const ValueKey('tutorial-recommended'),
            borderRadius: BorderRadius.circular(context.px(14)),
            onTap: () {
              Haptics.selection();
              setState(() => _chosen = true);
            },
            child: Padding(
              padding: context.pad(12, 10, 12, 10),
              child: Row(
                children: [
                  Icon(Icons.wb_twilight_rounded, color: green, size: context.px(15)),
                  SizedBox(width: context.px(8)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Mañana temprano', style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800, fontSize: context.px(12))),
                        Text('Te recomiendo esta', style: AppText.caption.copyWith(color: green, fontWeight: FontWeight.w800, fontSize: context.px(10))),
                      ],
                    ),
                  ),
                  Text('8,4', style: AppText.headline.copyWith(color: green, fontSize: context.px(15))),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 280)),
          curve: Curves.easeOutCubic,
          child: !_chosen
              ? const SizedBox(width: double.infinity)
              : Column(
                  children: [
                    SizedBox(height: context.px(10)),
                    Text('¿A qué hora?', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(14))),
                    SizedBox(height: context.px(6)),
                    TimeWheels(keyPrefix: 'tutorial', minute: _minute, onChanged: (minute) => setState(() => _minute = minute)),
                    SizedBox(height: context.px(10)),
                    MoodyButton(
                      key: const ValueKey('tutorial-save'),
                      label: 'Guardar a las ${TimeFormat.clockMinutes(_minute)}',
                      onPressed: () {
                        setState(() => _saved = true);
                        widget.onDone();
                      },
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// 5 · Completar: el círculo, la carita y el gasto.
class CompletePractice extends StatefulWidget {
  const CompletePractice({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<CompletePractice> createState() => _CompletePracticeState();
}

class _CompletePracticeState extends State<CompletePractice> {
  bool _asking = false;
  String? _face;

  double get _spend => switch (kCompletionFaces.where((f) => f.$1 == _face).firstOrNull?.$2) {
    TaskEnergyFeedback.good => 3,
    TaskEnergyFeedback.normal => 4,
    null => 0,
    _ => 5,
  };

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final done = _face != null;
    return Column(
      children: [
        Container(
          padding: context.pad(11, 9, 11, 9),
          decoration: BoxDecoration(color: moody.isDark ? Colors.white.withValues(alpha: .05) : MoodySurface.background(context), borderRadius: BorderRadius.circular(context.px(14))),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Estudiar',
                      style: AppText.cardTitle.copyWith(color: done ? moody.textMuted : moody.textPrimary, fontSize: context.px(12), decoration: done ? TextDecoration.lineThrough : null),
                    ),
                    Text('${TimeFormat.parts(9, 0)} · Estudio', style: AppText.caption.copyWith(color: moody.textSecondary, fontSize: context.px(9.5))),
                  ],
                ),
              ),
              InkResponse(
                key: const ValueKey('tutorial-check'),
                onTap: () {
                  unawaited(Sounds.play(AppSound.pop));
                  setState(() => _asking = true);
                },
                child: Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: context.px(26), color: done ? AppColors.leaf : AppColors.electricBlue),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: AppMotion.duration(context, const Duration(milliseconds: 280)),
          curve: Curves.easeOutCubic,
          child: !_asking
              ? const SizedBox(width: double.infinity)
              : Column(
                  children: [
                    SizedBox(height: context.px(12)),
                    Text('¿Cómo te fue?', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(14))),
                    SizedBox(height: context.px(8)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final (i, face) in kCompletionFaces.indexed)
                          SizedBox(
                            width: context.px(64),
                            child: FloatingFace(
                              key: ValueKey('tutorial-${face.$1}'),
                              icon: face.$4,
                              color: face.$5,
                              label: face.$6,
                              phase: i / 3,
                              size: context.px(30),
                              selected: _face == face.$1,
                              onTap: () {
                                setState(() => _face = face.$1);
                                widget.onDone();
                              },
                            ),
                          ),
                      ],
                    ),
                    if (done) ...[
                      SizedBox(height: context.px(12)),
                      Text('¿Cuánto tardaste?', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(14))),
                      SizedBox(height: context.px(6)),
                      DurationWheels(keyPrefix: 'tutorial-duration', minutes: null, onChanged: (_) {}),
                      SizedBox(height: context.px(10)),
                      TweenAnimationBuilder<double>(
                        key: ValueKey('tutorial-energy-$_face'),
                        tween: Tween(begin: 80, end: 80 - _spend),
                        duration: AppMotion.duration(context, const Duration(milliseconds: 900)),
                        curve: Curves.easeInOutCubic,
                        builder: (context, energy, _) => Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox.square(
                              dimension: context.px(30),
                              child: CircularProgressIndicator(value: energy / 100, strokeWidth: context.px(3.5), color: AppColors.leaf, backgroundColor: moody.textPrimary.withValues(alpha: .08)),
                            ),
                            SizedBox(width: context.px(8)),
                            Flexible(child: Text('Tu energía baja a ${energy.round()} %', style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11)))),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// 6 · Progreso: la racha y la calidad.
class ProgressPractice extends StatefulWidget {
  const ProgressPractice({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<ProgressPractice> createState() => _ProgressPracticeState();
}

class _ProgressPracticeState extends State<ProgressPractice> {
  bool _streak = false;
  bool _quality = false;

  void _tap(VoidCallback change) {
    Haptics.selection();
    setState(change);
    if (_streak && _quality) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SideIndicator(
                  key: const ValueKey('tutorial-streak'),
                  icon: Icons.local_fire_department_rounded,
                  color: AppColors.flame,
                  word: _streak ? '1 día' : '0 días',
                  detail: _streak ? '¡la encendiste!' : 'tócala',
                  label: 'Racha',
                  flame: true,
                  off: !_streak,
                  onTap: () => _tap(() => _streak = true),
                ),
              ),
              SizedBox(width: context.px(8)),
              Expanded(
                child: SideIndicator(
                  key: const ValueKey('tutorial-quality'),
                  icon: _quality ? Icons.sentiment_very_satisfied_rounded : Icons.spa_rounded,
                  color: AppColors.leaf,
                  word: _quality ? 'Muy bien' : 'Conociéndote',
                  detail: _quality ? '1 de 1' : 'tócala',
                  label: 'Calidad',
                  off: !_quality,
                  onTap: () => _tap(() => _quality = true),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: context.px(12)),
        Text(
          _streak && _quality
              ? 'Con unos días de uso te cuento qué mejorar, siempre con tus datos reales.'
              : _streak
              ? 'La racha cuenta los días seguidos en que completas algo.'
              : _quality
              ? 'La calidad dice cuánto hiciste como lo planeaste.'
              : 'Así se ve tu Progreso.',
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: moody.textSecondary, fontSize: context.px(11)),
        ),
      ],
    );
  }
}

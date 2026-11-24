// Qué hace: 9 · La página de la racha (PI2) y sus logros.
// Usado por: pantallas/principal/pantallas/pantalla_principal.dart,
//   pantallas/progreso/pantallas/pantalla_progreso.dart
// Depende de: algoritmo/indicadores_de_progreso.dart,
//   algoritmo/racha_y_logros.dart, comun/componentes/botones_y_tarjetas.dart,
//   comun/componentes/emoji.dart, comun/componentes/hoja_de_actividades.dart,
//   comun/componentes/hojas_y_ventanas.dart,
//   comun/componentes/pagina_de_lista.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, comun/navegacion/flujos.dart,
//   estado/controlador_de_la_app.dart,
//   pantallas/progreso/componentes/icono_brillante.dart,
//   servicios/formato_de_hora.dart, paquete provider
import '../../../comun/componentes/emoji.dart';
import '../componentes/icono_brillante.dart';
import 'package:flutter/material.dart';

import '../../../comun/diseno/escala.dart';
import 'package:provider/provider.dart';

import '../../../algoritmo/indicadores_de_progreso.dart';
import '../../../algoritmo/racha_y_logros.dart';
import '../../../servicios/formato_de_hora.dart';
import '../../../estado/controlador_de_la_app.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/hoja_de_actividades.dart';
import '../../../comun/componentes/hojas_y_ventanas.dart';
import '../../../comun/componentes/botones_y_tarjetas.dart';
import '../../../comun/navegacion/flujos.dart';
import '../../../comun/diseno/luz_de_fondo.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/componentes/pagina_de_lista.dart';

/// Racha y logros. Solo lo esencial: el número de días seguidos, el mejor día
/// (que se puede abrir) y los logros como hitos con el día en que se
/// consiguieron. Todo sale de las actividades y del historial real.
/// Abre «Tu racha», desde el encabezado, Progreso o un logro.
Future<void> openStreakPage(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StreakPage()));

/// «Tu racha»: los días seguidos, las semanas con los días cumplidos, tu mejor
/// día y los logros.
class StreakPage extends StatelessWidget {
  const StreakPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final summary = controller.streak;
    final today = controller.now;
    final indicators = ProfileIndicators.compute(tasks: controller.tasks, profile: controller.profile, now: today);
    final bestDay = indicators.bestDay;
    final on = summary.currentStreak > 0;

    final hero = Column(
      key: const ValueKey('streak-hero'),
      children: [
        Container(
          width: context.px(74),
          height: context.px(74),
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .2)),
          alignment: Alignment.center,
          child: on
              ? GlowingIcon(icon: Icons.local_fire_department_rounded, color: AppColors.flame, size: context.px(42), flame: true)
              : MoodyEmoji(Icons.local_fire_department_rounded, size: context.px(42), dim: true),
        ),
        SizedBox(height: context.px(4)),
        Text(
          '${summary.currentStreak}',
          key: const ValueKey('streak-number'),
          style: AppText.metric.copyWith(fontSize: context.px(38), height: 1, color: Colors.white, fontWeight: FontWeight.w900),
        ),
        Text(
          summary.currentStreak == 1 ? 'DÍA DE RACHA' : 'DÍAS DE RACHA',
          style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .85), fontWeight: FontWeight.w900, letterSpacing: context.px(.8), fontSize: context.px(9.5)),
        ),
        SizedBox(height: context.px(6)),
        Text(
          summary.activeToday
              ? '¡Hoy ya sumaste a tu racha!'
              : on
              ? 'Completa una actividad hoy para mantenerla.'
              : 'Completa una actividad para empezar tu racha.',
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: Colors.white.withValues(alpha: .92), fontSize: context.px(11)),
        ),
      ],
    );

    final bestStreak = _BestCard(
      colors: const [Color(0xFFFFA63D), Color(0xFFFF6A2B)],
      key: const ValueKey('streak-best'),
      child: Row(
        children: [
          const MoodyEmoji(Icons.local_fire_department_rounded, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mejor racha: ${summary.bestStreak} ${summary.bestStreak == 1 ? 'día' : 'días'}', style: AppText.cardTitle.copyWith(color: Colors.white)),
                Text(
                  on && summary.currentStreak >= summary.bestStreak ? '¡Es la que llevas ahora!' : 'La más larga hasta hoy',
                  style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .92)),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final best = _BestCard(
      colors: const [Color(0xFFFFB020), Color(0xFFF98A12)],
      key: const ValueKey('streak-best-day'),
      onTap: bestDay == null
          ? null
          : () => showActivityList(
              context,
              title: 'Tu mejor día',
              explanation: 'El día de los últimos 30 en que completaste más actividades.',
              onOpen: (task) => AppFlows.openTask(context, task),
              sections: [
                (TaskLabels.day(bestDay, today: today), [
                  for (final task in indicators.bestDayTasks)
                    ActivityEntry.task(task, detail: 'A las ${TimeFormat.clock(task.completedAt!)}'),
                ]),
              ],
            ),
      child: Row(
        children: [
          const MoodyEmoji(Icons.emoji_events_rounded, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bestDay == null ? 'Aún no hay un mejor día' : 'Mejor día: ${TaskLabels.day(bestDay, today: today)}',
                  style: AppText.cardTitle.copyWith(color: Colors.white),
                ),
                Text(
                  [
                    if (bestDay != null)
                      '${indicators.bestDayTasks.length} ${indicators.bestDayTasks.length == 1 ? 'actividad' : 'actividades'}',
                    if (bestDay == null) 'Completa algo y aparecerá aquí',
                  ].join(' · '),
                  style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .92)),
                ),
              ],
            ),
          ),
          if (bestDay != null) Icon(Icons.chevron_right_rounded, color: Colors.white),
        ],
      ),
    );

    final achievements = controller.achievements;
    final unlocked = achievements.where((a) => a.unlocked).length;
    final milestones = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Logros', style: AppText.sectionTitle.copyWith(color: moody.textPrimary))),
            Text('$unlocked de ${achievements.length}', style: AppText.pill.copyWith(color: moody.textSecondary)),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          key: const ValueKey('achievement-milestones'),
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < achievements.length; i++)
                _Milestone(
                  achievement: achievements[i],
                  date: controller.achievementDate(achievements[i].id),
                  today: today,
                  first: i == 0,
                  last: i == achievements.length - 1,
                ),
            ],
          ),
        ),
      ],
    );

    return ListPage(
      key: const ValueKey('indicator-page-Tu racha'),
      listKey: const ValueKey('page-title-Racha'),
      title: 'Tu racha',
      tone: StageTone.orange,
      // Viva cuando está encendida; apagada, más sobria.
      color: on ? const Color(0xFFFF8A1F) : (moody.isDark ? const Color(0xFF9A6A2E) : const Color(0xFFE0A860)),
      hero: 172,
      children: [
        hero,
        SizedBox(height: context.px(18)),
        best,
        SizedBox(height: context.px(7)),
        bestStreak,
        SizedBox(height: context.px(14)),
        milestones,
        SizedBox(height: context.px(14)),
        _Weeks(active: summary.activeDays, today: DateTime(today.year, today.month, today.day)),
        SizedBox(height: context.px(12)),
        Text(
          'Un día cuenta si completaste al menos una actividad. Mide constancia, no cantidad ni horas.',
          key: const ValueKey('streak-rule'),
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5)),
        ),
      ],
    );
  }
}

/// Una tarjeta con degradado: el mejor día y la mejor racha.
class _BestCard extends StatelessWidget {
  const _BestCard({super.key, required this.colors, required this.child, this.onTap});

  final List<Color> colors;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.px(18));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        boxShadow: [BoxShadow(color: colors.last.withValues(alpha: .45), blurRadius: context.px(16), spreadRadius: -context.px(4), offset: Offset(0, context.px(4)))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: radius, onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), child: child)),
      ),
    );
  }
}

/// Las últimas semanas, una por fila: cada día cumplido, con su llama; los
/// seguidos se unen.
class _Weeks extends StatelessWidget {
  const _Weeks({required this.active, required this.today});

  final Set<DateTime> active;
  final DateTime today;

  static const _count = 6;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final monday = DateTime(today.year, today.month, today.day - (today.weekday - 1));
    final size = context.px(24);
    Widget label(String text, {double? width}) => SizedBox(
      width: width,
      child: Text(text, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9))),
    );
    Widget week(int back) {
      final start = DateTime(monday.year, monday.month, monday.day - 7 * back);
      final days = [for (var i = 0; i < 7; i++) DateTime(start.year, start.month, start.day + i)];
      final done = days.where(active.contains).length;
      return Padding(
        padding: EdgeInsets.only(top: context.px(5)),
        child: Row(
          key: ValueKey('streak-week-$back'),
          children: [
            SizedBox(
              width: context.px(42),
              child: Text(
                back == 0 ? 'Esta' : '${start.day} ${TaskLabels.months[start.month - 1].substring(0, 3)}',
                style: AppText.caption.copyWith(color: back == 0 ? moody.textPrimary : moody.textMuted, fontWeight: FontWeight.w700, fontSize: context.px(9.5)),
              ),
            ),
            for (final (i, day) in days.indexed)
              Expanded(
                child: SizedBox(
                  height: size,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // La unión con el día anterior y el siguiente.
                      if (active.contains(day))
                        Row(
                          children: [
                            Expanded(child: Container(height: size, color: i > 0 && active.contains(days[i - 1]) ? AppColors.flame.withValues(alpha: .2) : null)),
                            Expanded(child: Container(height: size, color: i < 6 && active.contains(days[i + 1]) ? AppColors.flame.withValues(alpha: .2) : null)),
                          ],
                        ),
                      Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active.contains(day) ? const Color(0xFFFFB020).withValues(alpha: .28) : moody.textPrimary.withValues(alpha: day.isAfter(today) ? .03 : .07),
                          border: day == today && !active.contains(day) ? Border.all(color: AppColors.flame, width: 1.6) : null,
                        ),
                        child: active.contains(day)
                            ? Semantics(label: 'Cumplido', child: MoodyEmoji(Icons.local_fire_department_rounded, size: size * .72))
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            SizedBox(
              width: context.px(26),
              child: done == 7
                  ? const Icon(Icons.star_rounded, color: AppColors.amber, size: 18, semanticLabel: 'Semana completa')
                  : Text('$done/7', textAlign: TextAlign.right, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w700, fontSize: context.px(9))),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const ValueKey('streak-weeks'),
      padding: context.pad(12, 11, 12, 12),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(18)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Tus semanas', style: AppText.headline.copyWith(color: moody.textPrimary, fontSize: context.px(13))),
          SizedBox(height: context.px(7)),
          Row(
            children: [
              SizedBox(width: context.px(42)),
              for (final letter in const ['L', 'M', 'X', 'J', 'V', 'S', 'D']) Expanded(child: label(letter)),
              SizedBox(width: context.px(26)),
            ],
          ),
          for (var back = 0; back < _count; back++) week(back),
        ],
      ),
    );
  }
}

class _Milestone extends StatelessWidget {
  const _Milestone({required this.achievement, required this.date, required this.today, required this.first, required this.last});

  final Achievement achievement;
  final DateTime? date;
  final DateTime today;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final unlocked = achievement.unlocked;
    final color = unlocked ? AppColors.amber : moody.textMuted;
    final line = moody.textMuted.withValues(alpha: 0.3);
    return SizedBox(
      key: ValueKey('milestone-${achievement.id}'),
      width: 116,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showAchievement(context, achievement, date, today),
        child: Column(
          children: [
            SizedBox(
              height: 52,
              child: Row(
                children: [
                  Expanded(child: Container(height: 3, color: first ? Colors.transparent : line)),
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: unlocked ? AppColors.amber.withValues(alpha: 0.18) : moody.surfaceSunken,
                      border: Border.all(color: color, width: 2),
                    ),
                    child: MoodyEmoji(unlocked ? Icons.workspace_premium_rounded : Icons.lock_outline_rounded, color: color, size: 28, dim: !unlocked),
                  ),
                  Expanded(child: Container(height: 3, color: last ? Colors.transparent : line)),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                achievement.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              unlocked
                  ? (date == null ? 'Conseguido' : TaskLabels.day(date!, today: today))
                  : '${achievement.progress.clamp(0, achievement.goal)} de ${achievement.goal}',
              key: ValueKey('milestone-state-${achievement.id}'),
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: unlocked ? AppColors.amber : moody.textSecondary, fontSize: context.px(7.6)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cómo se consigue un logro, cuánto falta y, si ya se consiguió, cuándo.
Future<void> _showAchievement(BuildContext context, Achievement achievement, DateTime? date, DateTime today) => showMoodySheet<void>(
  context,
  builder: (sheetContext) {
    final moody = sheetContext.moody;
    final unlocked = achievement.unlocked;
    final progress = achievement.progress.clamp(0, achievement.goal);
    return SheetScaffold(
      title: achievement.title,
      children: [
        Column(
          key: const ValueKey('achievement-detail'),
          children: [
            MoodyEmoji(unlocked ? Icons.workspace_premium_rounded : Icons.lock_outline_rounded, size: 56, dim: !unlocked),
            const SizedBox(height: 8),
            Text('Cómo conseguirlo', style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(achievement.description, textAlign: TextAlign.center, style: AppText.body.copyWith(color: moody.textPrimary)),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: achievement.ratio,
                minHeight: 8,
                color: unlocked ? AppColors.amber : AppColors.leaf,
                backgroundColor: moody.surfaceSunken,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              unlocked
                  ? (date == null ? 'Conseguido' : 'Conseguido ${TaskLabels.day(date, today: today).toLowerCase()}')
                  : 'Llevas $progress de ${achievement.goal}',
              style: AppText.caption.copyWith(color: unlocked ? AppColors.amber : moody.textSecondary, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ],
    );
  },
);

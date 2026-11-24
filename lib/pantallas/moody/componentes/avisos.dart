// Qué hace: 1 · Los avisos de abajo (AV1–AV7): su tarjeta, sus botones y el
//   carrete.
// Usado por: pantallas/moody/pantallas/pantalla_moody.dart
// Depende de: comun/componentes/boton_con_relieve.dart,
//   comun/componentes/carrete_deslizable.dart, comun/diseno/escala.dart,
//   comun/diseno/movimiento.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, servicios/vibracion.dart
import '../../../comun/componentes/boton_con_relieve.dart';
import 'package:flutter/material.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/diseno/tema.dart';
import '../../../comun/componentes/carrete_deslizable.dart';
import '../../../comun/diseno/escala.dart';
import '../../../comun/diseno/movimiento.dart' show MotionScope;
import '../../../comun/diseno/superficies.dart';

enum NoticeActionStyle { good, info, warn, plain, text }

class NoticeAction {
  const NoticeAction(this.label, this.style, this.onTap, {this.key});

  final String label;
  final NoticeActionStyle style;
  final VoidCallback onTap;
  final String? key;
}

class HomeNotice {
  const HomeNotice(this.id, {required this.text, this.actions = const [], this.important = false, this.small, this.good = false});

  final String id;
  final List<InlineSpan> text;
  final List<NoticeAction> actions;
  final bool important;
  final String? small;
  final bool good;
}

/// Los avisos en un carrusel en bucle con puntos; los importantes, naranjas.
/// Se desliza con el dedo; cada aviso toma su propia altura.
class NoticeReel extends StatelessWidget {
  const NoticeReel({super.key, required this.notices, required this.page, required this.onPage});

  final List<HomeNotice> notices;
  final int page;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final loop = notices.length > 1;
    return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwipeReel(
            page: page % notices.length,
            onPage: onPage,
            anchor: 1,
            gap: 0,
            children: [for (final notice in notices) NoticeCard(key: ValueKey('notice-${notice.id}'), notice: notice)],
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
    );
  }
}

/// Un aviso (`.slot`). En oscuro, gris casi negro con su luz; en claro,
/// blanco, con su luz y flotando.
class NoticeCard extends StatelessWidget {
  const NoticeCard({super.key, required this.notice});

  final HomeNotice notice;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final glow = notice.good
        ? AppColors.leaf
        : notice.important
        ? AppColors.amber
        : AppColors.electricBlue;
    final card = Container(
      margin: EdgeInsets.symmetric(horizontal: context.px(14)),
      padding: context.pad(11, 11, 11, 9),
      decoration: BoxDecoration(
        color: MoodySurface.card(context),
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

  final NoticeAction action;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      action.label,
      style: AppText.pill.copyWith(fontSize: context.px(11)),
    );
    final key = action.key == null ? null : ValueKey<String>(action.key!);
    if (action.style == NoticeActionStyle.text) {
      return TextButton(
        key: key,
        onPressed: () {
          Haptics.selection();
          action.onTap();
        },
        style: TextButton.styleFrom(foregroundColor: context.moody.textSecondary, padding: context.pad(10, 7, 10, 7)),
        child: text,
      );
    }
    final colors = switch (action.style) {
      NoticeActionStyle.good => reliefSoftGreen(context),
      NoticeActionStyle.info => reliefSoftBlue(context),
      NoticeActionStyle.warn => reliefSoftAmber(context),
      _ => reliefPlain(context),
    };
    return ReliefButton(
      key: key,
      onPressed: action.onTap,
      face: colors.face,
      lip: colors.lip,
      border: colors.border,
      radius: 11,
      lipHeight: 2.6,
      padding: context.pad(13, 7, 13, 7),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: colors.ink),
        child: Text(action.label, style: AppText.pill.copyWith(color: colors.ink, fontSize: context.px(11))),
      ),
    );
  }
}

// Qué hace: 7 · Título, Mes/Semana, Hoy, Listas y el «+».
// Usado por: comun/componentes/pagina_de_lista.dart,
//   pantallas/agenda/pantallas/pantalla_agenda.dart
// Depende de: comun/diseno/escala.dart, comun/diseno/luz_de_fondo.dart,
//   comun/diseno/superficies.dart, comun/diseno/tema.dart, servicios/vibracion.dart
import '../../../comun/diseno/luz_de_fondo.dart';
import 'package:flutter/material.dart';
import '../../../comun/diseno/escala.dart';
import '../../../servicios/vibracion.dart';
import '../../../comun/diseno/superficies.dart';
import '../../../comun/diseno/tema.dart';

/// `.plus`: el botón redondo para crear desde la Agenda.
class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.onTap});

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
class AgendaTitles extends StatelessWidget {
  const AgendaTitles({super.key, required this.title, required this.line, this.titleKey});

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
class MonthWeekSwitch extends StatelessWidget {
  const MonthWeekSwitch({super.key, required this.week, required this.onChanged});

  final bool week;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = context.moody.isDark;
    final width = context.px(44);
    final height = context.px(20);
    final duration = AppMotion.duration(context, const Duration(milliseconds: 320));
    Widget part(String label, bool on, VoidCallback tap, Key key) => GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: SizedBox(
        width: width,
        height: height,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: duration,
            style: DefaultTextStyle.of(context).style.merge(AppText.pill).copyWith(fontSize: context.px(8.5), color: on ? Colors.white : (dark ? Colors.white.withValues(alpha: .8) : context.moody.textSecondary)),
            child: Text(label, maxLines: 1),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      // La luz solo llega al título: en claro los controles son blancos.
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: .14) : MoodySurface.card(context),
        borderRadius: BorderRadius.circular(99),
        boxShadow: MoodySurface.shadow(context),
      ),
      child: Stack(
        children: [
          // El azul del fondo se desliza de uno a otro.
          AnimatedPositioned(
            duration: duration,
            curve: Curves.easeOutBack,
            left: week ? width : 0,
            width: width,
            top: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: StageTone.blue.colorFor(dark)),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              part('Mes', !week, () => onChanged(false), const ValueKey('agenda-month')),
              part('Semana', week, () => onChanged(true), const ValueKey('agenda-week')),
            ],
          ),
        ],
      ),
    );
  }
}

class AgendaPill extends StatelessWidget {
  const AgendaPill({super.key, required this.label, required this.onTap, this.solid = false, this.icon});

  final IconData? icon;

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
      boxShadow: MoodySurface.shadow(context),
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: context.px(10), color: solid || !context.moody.isDark ? const Color(0xFF10141C) : Colors.white), SizedBox(width: context.px(3))],
            Text(label, style: AppText.pill.copyWith(fontSize: context.px(8.5), color: solid || !context.moody.isDark ? const Color(0xFF10141C) : Colors.white)),
          ],
        ),
      ),
    ),
  ));
}

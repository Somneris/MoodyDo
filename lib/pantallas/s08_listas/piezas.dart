// Qué hace: 8 · Piezas de Listas: la página con su luz y título (lTop), los títulos
//   de grupo, la fila (.lr) y la lista vacía (LIS4).
// Usado por: pantallas/s08_listas/categoria_lista.dart,
//   pantallas/s08_listas/lista_rapida.dart, pantallas/s08_listas/notas.dart,
//   pantallas/s09_progreso/indicadores.dart,
//   pantallas/s10_cuenta/como_funciona_moody.dart,
//   pantallas/s10_cuenta/cuenta.dart, pantallas/s10_cuenta/eliminar_cuenta.dart,
//   pantallas/s10_cuenta/notificaciones.dart,
//   pantallas/s10_cuenta/preferencias.dart, pantallas/s11_notificaciones/panel.dart
// Depende de: models/task.dart, pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/luz.dart,
//   pantallas/s00_lenguaje_visual/navegacion.dart,
//   pantallas/s00_lenguaje_visual/tema.dart
import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/luz.dart';
import '../s00_lenguaje_visual/navegacion.dart';
import '../s00_lenguaje_visual/tema.dart';

/// Una página de Listas (`lTop` del artifact): la luz de arriba (del color de
/// la categoría, si es una), ‹ y el título grande, una línea pequeña y el
/// contenido.
class ListPage extends StatelessWidget {
  const ListPage({super.key, required this.title, required this.children, this.subtitle, this.tone = StageTone.blue, this.color, this.band = .22, this.bottom, this.backKey, this.listKey, this.nav = false});

  /// El menú de abajo, en las listas de la Agenda.
  final bool nav;

  /// Clave de la lista (para desplazarla en las pruebas).
  final Key? listKey;

  final String title;
  final String? subtitle;
  final StageTone tone;

  /// El color de la categoría (LIS2), en lugar de [tone].
  final Color? color;
  final double band;
  final List<Widget> children;

  /// Algo fijo abajo (por ejemplo, el campo para escribir una nota).
  final Widget? bottom;
  final Key? backKey;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final showNav = nav && MediaQuery.viewInsetsOf(context).bottom == 0;
    final space = showNav ? MoodyBottomNav.spaceOf(context) : 0.0;
    return Scaffold(
      backgroundColor: moody.background,
      body: LightStage(
        tone: tone,
        color: color,
        band: band,
        child: Stack(children: [SafeArea(
          child: Column(
            children: [
              // `lTop`: ‹ y el título quedan fijos arriba.
              Padding(
                padding: context.pad(10, 2, 10, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          key: backKey ?? const ValueKey('list-back'),
                          tooltip: 'Volver',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: Icon(Icons.chevron_left_rounded, color: Colors.white, size: context.px(20)),
                        ),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(21), fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: EdgeInsets.only(left: context.px(16), bottom: context.px(4)),
                        child: Text(
                          subtitle!,
                          style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .85), fontSize: context.px(10.5)),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(key: listKey, padding: context.pad(10, 8, 10, 24) + EdgeInsets.only(bottom: bottom == null ? space : 0), children: [...children]),
              ),
              if (bottom != null) Padding(padding: EdgeInsets.only(bottom: space), child: bottom),
            ],
          ),
        ),
        if (showNav) const Positioned(left: 0, right: 0, bottom: 0, child: PageNav(selected: 0)),
        ]),
      ),
    );
  }
}

/// Un título de grupo (`.lrows .h`): «Atrasadas» en ámbar, el resto en gris.
class ListGroupTitle extends StatelessWidget {
  const ListGroupTitle(this.text, {super.key, this.warn = false});

  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(context.px(6), context.px(10), context.px(6), context.px(2)),
    child: Text(
      text.toUpperCase(),
      style: AppText.caption.copyWith(color: warn ? AppColors.amber : context.moody.textMuted, fontWeight: FontWeight.w800, letterSpacing: context.px(.7), fontSize: context.px(9)),
    ),
  );
}

/// Una fila (`.lr`): el círculo del tipo (cuadrado si es evento, ámbar si
/// está atrasada), el título, una línea pequeña y algo a la derecha.
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.task, required this.line, this.trailing, this.warn = false, this.onTap, this.lineKey});

  final Task task;
  final String line;
  final String? trailing;
  final bool warn;
  final VoidCallback? onTap;
  final Key? lineKey;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final color = warn ? AppColors.amber : (task.isEvent ? AppColors.electricBlue : (task.isNote ? const Color(0xFF8660EE) : moody.textMuted));
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: context.pad(6, 7, 6, 7),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: moody.textPrimary.withValues(alpha: .08))),
        ),
        child: Row(
          children: [
            Container(
              width: context.px(14),
              height: context.px(14),
              decoration: BoxDecoration(
                shape: task.isEvent ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: task.isEvent ? BorderRadius.circular(context.px(4)) : null,
                border: Border.all(color: color, width: 1.8),
              ),
            ),
            SizedBox(width: context.px(9)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5)),
                  ),
                  Text(
                    line,
                    key: lineKey,
                    style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10)),
                  ),
                ],
              ),
            ),
            if (trailing != null)
              Text(
                trailing!,
                style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(10)),
              ),
          ],
        ),
      ),
    );
  }
}

/// La lista vacía (LIS4): un título y una línea, centrados.
class ListEmpty extends StatelessWidget {
  const ListEmpty({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.pad(30, 60, 30, 20),
    child: Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppText.headline.copyWith(color: context.moody.textPrimary, fontSize: context.px(14)),
        ),
        SizedBox(height: context.px(6)),
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: context.moody.textSecondary, fontSize: context.px(11)),
        ),
      ],
    ),
  );
}

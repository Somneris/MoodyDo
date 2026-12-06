// Qué hace: 8 · Piezas de Listas: la página con su luz y título (lTop), los títulos
//   de grupo, la fila (.lr) y la lista vacía (LIS4).
// Usado por: pantallas/como_funciona/pantallas/como_funciona_moody.dart,
//   pantallas/cuenta/componentes/lista_de_rutinas.dart,
//   pantallas/cuenta/pantallas/ajustes_de_notificaciones.dart,
//   pantallas/cuenta/pantallas/editar_preferencias.dart,
//   pantallas/cuenta/pantallas/eliminar_cuenta.dart,
//   pantallas/cuenta/pantallas/pantalla_cuenta.dart,
//   pantallas/energia/pantallas/tu_energia.dart,
//   pantallas/listas/pantallas/lista_de_categoria.dart,
//   pantallas/listas/pantallas/notas.dart,
//   pantallas/listas/pantallas/pantalla_listas.dart,
//   pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart,
//   pantallas/notificaciones/pantallas/pantalla_notificaciones.dart,
//   pantallas/progreso/pantallas/pagina_de_indicador.dart,
//   pantallas/progreso/pantallas/tu_racha.dart
// Depende de: comun/componentes/medir_alto.dart, comun/diseno/escala.dart,
//   comun/diseno/luz_de_fondo.dart, comun/diseno/superficies.dart,
//   comun/diseno/tema.dart, comun/navegacion/dentro_de_agenda.dart,
//   modelos/actividad.dart, pantallas/agenda/componentes/controles_de_agenda.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../modelos/actividad.dart';
import '../../pantallas/agenda/componentes/controles_de_agenda.dart' show AddButton;
import '../diseno/escala.dart';
import '../diseno/superficies.dart';
import '../navegacion/dentro_de_agenda.dart';
import 'medir_alto.dart';
import '../diseno/luz_de_fondo.dart';
import '../diseno/tema.dart';

/// Una página con ‹ y el título grande sobre la luz. El título queda fijo con
/// su color; la luz de debajo se desplaza con el contenido.
class ListPage extends StatefulWidget {
  const ListPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.tone = StageTone.blue,
    this.color,
    this.hero = 0,
    this.bottom,
    this.backKey,
    this.listKey,
    this.trailing,
    this.centered = false,
    this.addCategory,
    this.addNote = false,
    this.canAdd = false,
  });

  /// El contenido, al centro de la página (si cabe).
  final bool centered;

  /// Algo a la derecha del título (por ejemplo, editar la categoría).
  final Widget? trailing;

  /// Clave de la lista (para desplazarla en las pruebas).
  final Key? listKey;

  final String title;
  final String? subtitle;
  final StageTone tone;

  /// El color de la categoría (LIS2), en lugar de [tone].
  final Color? color;

  /// Alto (en px de la propuesta de diseño) de lo que va en blanco bajo el título, además
  /// del subtítulo: la luz llega hasta ahí.
  final double hero;
  final List<Widget> children;

  /// Algo fijo abajo (por ejemplo, Guardar).
  final Widget? bottom;
  final Key? backKey;

  /// El «+» de la Agenda, con la categoría o la nota ya elegida.
  final bool canAdd;
  final String? addCategory;
  final bool addNote;

  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  final _scroll = ValueNotifier<double>(0);
  double _head = 0;
  double _subtitle = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final inside = InsideAgenda.of(context);
    final top = inside == null ? MediaQuery.paddingOf(context).top : 0.0;
    // Lo que ocupa el menú (o el borde del teléfono).
    final space = MediaQuery.paddingOf(context).bottom;
    final pinned = top + _head;
    final cover = pinned + _subtitle + context.px(widget.hero) + context.px(6);
    if (inside != null && (ModalRoute.of(context)?.isCurrent ?? true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
        inside.light.value = AgendaLight(color: widget.color ?? widget.tone.colorFor(moody.isDark), cover: cover, pinned: pinned);
        inside.scroll.value = _scroll.value;
      });
    }
    final subtitle = widget.subtitle == null
        ? null
        : MeasureHeight(
            onChanged: (height) {
              if (mounted && height != _subtitle) setState(() => _subtitle = height);
            },
            child: Padding(
              padding: EdgeInsets.fromLTRB(context.px(6), context.px(1), context.px(6), context.px(10)),
              child: Text(
                widget.subtitle!,
                style: AppText.caption.copyWith(color: Colors.white.withValues(alpha: .92), fontSize: context.px(10.5)),
              ),
            ),
          );
    final padding = context.pad(10, 2, 10, 24) + EdgeInsets.only(bottom: widget.bottom == null ? space : 0);
    final list = widget.centered
        ? LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              key: widget.listKey,
              padding: padding,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - padding.vertical)),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ?subtitle,
                      Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children)),
                    ],
                  ),
                ),
              ),
            ),
          )
        : ListView(key: widget.listKey, padding: padding, children: [?subtitle, ...widget.children]);
    final content = Column(
      children: [
        MeasureHeight(
          onChanged: (height) {
            if (mounted && height != _head) setState(() => _head = height);
          },
          child: Padding(
            padding: context.pad(10, inside == null ? 14 : 2, 10, 4),
            child: Row(
              children: [
                IconButton(
                  key: widget.backKey ?? const ValueKey('list-back'),
                  tooltip: 'Volver',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(Icons.chevron_left_rounded, color: Colors.white, size: context.px(20)),
                ),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.headline.copyWith(color: Colors.white, fontSize: context.px(20), height: 1.1, fontWeight: FontWeight.w800),
                  ),
                ),
                ?widget.trailing,
              ],
            ),
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
                _scroll.value = notification.metrics.pixels;
                if (inside != null && (ModalRoute.of(context)?.isCurrent ?? true)) inside.scroll.value = _scroll.value;
              }
              return false;
            },
            child: list,
          ),
        ),
        if (widget.bottom != null)
          Padding(
            padding: EdgeInsets.only(bottom: space),
            child: MediaQuery.removePadding(context: context, removeBottom: true, child: widget.bottom!),
          ),
      ],
    );
    final body = Stack(
      children: [
        Positioned.fill(
          child: SafeArea(
            top: inside == null,
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: DesignScale.columnWidth), child: content),
            ),
          ),
        ),
        if (widget.canAdd && inside != null)
          Positioned(
            right: context.columnSide + context.px(16),
            bottom: context.px(6) + space,
            child: AddButton(onTap: () => inside.onAdd(category: widget.addCategory, note: widget.addNote)),
          ),
      ],
    );
    if (inside != null) return Material(type: MaterialType.transparency, child: body);
    return Scaffold(
      backgroundColor: moody.background,
      // Con algo grande al centro (la racha, la energía), la luz va detrás.
      body: widget.hero > 0
          ? LightStage(tone: widget.tone, color: widget.color, cover: _head == 0 ? null : cover, band: .5, glowWide: 1.25, rise: widget.color ?? widget.tone.colorFor(moody.isDark), riseSoft: true, scroll: _scroll, pinned: pinned, child: body)
          : LightStage.agenda(tone: widget.tone, color: widget.color, cover: _head == 0 ? null : cover, band: LightStage.agendaBand(context), scroll: _scroll, pinned: pinned, child: body),
    );
  }
}

/// Un grupo de actividades en su recuadro, con su nombre arriba.
class ListGroup extends StatelessWidget {
  const ListGroup({super.key, required this.title, required this.children, this.icon, this.color, this.count});

  final String title;
  final IconData? icon;
  final Color? color;
  final int? count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final ink = color ?? moody.textSecondary;
    return Container(
      margin: EdgeInsets.only(bottom: context.px(9)),
      padding: context.pad(8, 9, 8, 4),
      decoration: BoxDecoration(color: MoodySurface.card(context), borderRadius: BorderRadius.circular(context.px(18)), boxShadow: MoodySurface.shadow(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: context.pad(4, 0, 4, 6),
            child: Row(
              children: [
                if (icon != null) ...[Icon(icon, size: context.px(12), color: ink), SizedBox(width: context.px(5))],
                Expanded(
                  child: Text(title, style: AppText.cardTitle.copyWith(color: color ?? moody.textPrimary, fontSize: context.px(11))),
                ),
                Text('${count ?? children.length}', style: AppText.pill.copyWith(color: moody.textMuted, fontSize: context.px(10))),
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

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

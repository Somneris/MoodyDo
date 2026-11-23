// Qué hace: 0 · Tarjetas que se deslizan con el dedo como un carrete, con el alto
//   animado.
// Usado por: pantallas/moody/componentes/avisos.dart,
//   pantallas/progreso/componentes/lo_que_encontre.dart
// Depende de: comun/diseno/tema.dart, servicios/vibracion.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../servicios/vibracion.dart';
import '../diseno/tema.dart';

/// Tarjetas que se deslizan con el dedo, como las fotos de un carrete: la
/// siguiente va entrando mientras se mueve y el alto pasa poco a poco del de
/// una al de la otra. Da la vuelta al final.
class SwipeReel extends StatefulWidget {
  const SwipeReel({super.key, required this.page, required this.onPage, required this.children, this.gap = 12, this.anchor = 0});

  final int page;
  final ValueChanged<int> onPage;
  final List<Widget> children;
  final double gap;

  /// Dónde se apoyan las de distinto alto: 0 arriba, 1 abajo.
  final double anchor;

  @override
  State<SwipeReel> createState() => _SwipeReelState();
}

class _SwipeReelState extends State<SwipeReel> with SingleTickerProviderStateMixin {
  late final _position = AnimationController.unbounded(vsync: this, value: widget.page.toDouble());
  double _width = 1;
  int _settled = 0;

  int get _count => widget.children.length;

  @override
  void initState() {
    super.initState();
    _settled = widget.page;
  }

  @override
  void didUpdateWidget(SwipeReel old) {
    super.didUpdateWidget(old);
    if (_count != old.children.length) {
      _settled = widget.page;
      _position.value = widget.page.toDouble();
    } else if (widget.page != _settled) {
      // Se tocó un punto: va por el camino más corto.
      var delta = (widget.page - _position.value.round() % _count).toDouble();
      if (delta > _count / 2) delta -= _count;
      if (delta < -_count / 2) delta += _count;
      _settle(_position.value.round() + delta.round());
    }
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  void _settle(int target) {
    _settled = target % _count;
    _position.animateTo(target.toDouble(), duration: AppMotion.duration(context, const Duration(milliseconds: 320)), curve: Curves.easeOutCubic);
  }

  void _end(double velocity) {
    final base = _position.value;
    var target = base.round();
    if (velocity.abs() > 250) target = velocity < 0 ? base.ceil() : base.floor();
    final page = target % _count;
    if (page != _settled) Haptics.selection();
    final changed = page != widget.page;
    _settle(target);
    if (changed) widget.onPage(page);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onHorizontalDragStart: _count < 2 ? null : (_) => _position.stop(),
    onHorizontalDragUpdate: _count < 2 ? null : (d) => _position.value -= d.delta.dx / _width,
    onHorizontalDragEnd: _count < 2 ? null : (d) => _end(d.primaryVelocity ?? 0),
    onHorizontalDragCancel: _count < 2 ? null : () => _end(0),
    child: LayoutBuilder(
      builder: (context, box) {
        _width = math.max(1, box.maxWidth);
        return AnimatedBuilder(
          animation: _position,
          builder: (context, _) => _ReelLayout(
            position: _position.value,
            gap: widget.gap,
            anchor: widget.anchor,
            children: [for (final child in widget.children) RepaintBoundary(key: child.key == null ? null : ValueKey(('reel', child.key)), child: child)],
          ),
        );
      },
    ),
  );
}

class _ReelLayout extends MultiChildRenderObjectWidget {
  const _ReelLayout({required this.position, required this.gap, required this.anchor, required super.children});

  final double position;
  final double gap;
  final double anchor;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderReel(position, gap, anchor);

  @override
  void updateRenderObject(BuildContext context, _RenderReel renderObject) => renderObject.update(position, gap, anchor);

  @override
  MultiChildRenderObjectElement createElement() => _ReelElement(this);
}

/// Las tarjetas que no se ven no cuentan como visibles.
class _ReelElement extends MultiChildRenderObjectElement {
  _ReelElement(super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    for (final child in children) {
      final data = child.renderObject?.parentData;
      if (data is _ReelParentData && data.visible) visitor(child);
    }
  }
}

class _ReelParentData extends ContainerBoxParentData<RenderBox> {
  bool visible = false;
}

class _RenderReel extends RenderBox with ContainerRenderObjectMixin<RenderBox, _ReelParentData>, RenderBoxContainerDefaultsMixin<RenderBox, _ReelParentData> {
  _RenderReel(this._position, this._gap, this._anchor);

  double _position;
  double _gap;
  double _anchor;

  void update(double position, double gap, double anchor) {
    if (position == _position && gap == _gap && anchor == _anchor) return;
    _position = position;
    _gap = gap;
    _anchor = anchor;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ReelParentData) child.parentData = _ReelParentData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final items = getChildrenAsList();
    if (items.isEmpty) {
      size = constraints.constrain(Size(width, 0));
      return;
    }
    for (final child in items) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    }
    final low = _position.floor();
    final t = _position - low;
    final from = items[low % items.length].size.height, to = items[(low + 1) % items.length].size.height;
    size = constraints.constrain(Size(width, from + (to - from) * t));
    for (final (i, child) in items.indexed) {
      var offset = (i - _position) % items.length;
      if (offset > items.length / 2) offset -= items.length;
      final data = child.parentData! as _ReelParentData;
      data.visible = offset.abs() < .999;
      data.offset = Offset(offset * (width + _gap), (size.height - child.size.height) * _anchor);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in getChildrenAsList()) {
      final data = child.parentData! as _ReelParentData;
      if (data.visible) context.paintChild(child, data.offset + offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in getChildrenAsList()) {
      final data = child.parentData! as _ReelParentData;
      if (!data.visible) continue;
      final hit = result.addWithPaintOffset(
        offset: data.offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final child in getChildrenAsList()) {
      if ((child.parentData! as _ReelParentData).visible) visitor(child);
    }
  }
}

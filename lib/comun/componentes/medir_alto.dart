// Qué hace: 0 · Mide el alto de una pieza, para que la luz cubra el texto blanco.
// Usado por: comun/componentes/pagina_de_lista.dart,
//   comun/componentes/sesion_con_moody.dart,
//   pantallas/entrada/pantallas/configuracion_inicial.dart,
//   pantallas/entrada/pantallas/tutorial.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Avisa cuánto mide de alto su hijo, para acomodar la luz detrás.
class MeasureHeight extends SingleChildRenderObjectWidget {
  const MeasureHeight({super.key, required this.onChanged, required super.child});

  final ValueChanged<double> onChanged;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasure(onChanged);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasure renderObject) => renderObject.onChanged = onChanged;
}

class _RenderMeasure extends RenderProxyBox {
  _RenderMeasure(this.onChanged);

  ValueChanged<double> onChanged;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (_last == size.height) return;
    _last = size.height;
    final height = size.height;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChanged(height));
  }
}

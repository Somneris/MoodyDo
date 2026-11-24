// Cubre: el color de la barra de estado en la web.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/comun/diseno/luz_de_fondo.dart';

void main() {
  const blue = Color(0xFF2D7CFF), white = Color(0xFFFFFFFF), black = Color(0xFF030508);
  const size = Size(402, 874);
  const v = StageValues(blue, .5, .5, .5, 1, blue, 1);

  test('in light it is the color of the light at the top', () {
    expect(topColorOf(v, size, background: white, dark: false), blue);
    expect(topColorOf(v, size, background: white, dark: false, moved: 2000), white, reason: 'la luz ya se desplazó');
    expect(topColorOf(v, size, background: white, dark: false, moved: 2000, pinned: 60), blue, reason: 'el encabezado fijo conserva el color');
  });

  test('at the bottom it is the light that rises', () {
    expect(bottomColorOf(v, background: white, dark: false, soft: false), blue);
    expect(bottomColorOf(const StageValues(blue, .5, .5, .5, 1, blue, 0), background: white, dark: false, soft: true), white);
  });

  test('in dark it is a tint between the background and the light', () {
    final top = topColorOf(v, size, background: black, dark: true);
    expect(top.b, greaterThan(black.b));
    expect(top.b, lessThan(blue.b));
    expect(topColorOf(v, size, background: black, dark: true, moved: 300, pinned: 60), black);
  });
}

// Qué hace: Color e icono de cada categoría, los mismos en el formulario, el perfil
//   y el calendario.
// Usado por: comun/componentes/botones_y_tarjetas.dart,
//   estado/controlador_de_la_app.dart, main.dart,
//   pantallas/cuenta/componentes/editor_de_categorias.dart
// Depende de: modelos/categoria.dart
// Notas: Estático; AppController lo configura con las categorías del perfil.
import 'package:flutter/material.dart';

import '../modelos/categoria.dart';

/// Color e icono de cada categoría, los mismos en el formulario, el perfil y el
/// calendario. Si el usuario no eligió, se deducen del nombre.
///
/// Es estático, como `TimeFormat`, porque las etiquetas se dibujan en muchos
/// sitios sin acceso al perfil. `AppController` lo configura al cargar o
/// guardar el perfil.
class CategoryStyle {
  CategoryStyle._();

  /// Colores que se pueden elegir, en orden fijo. Acompañan al azul y al verde
  /// de la app; el naranja y el rojo se reservan para los avisos.
  static const palette = <Color>[
    Color(0xFF17A2B8), // turquesa
    Color(0xFF2D7CFF), // azul
    Color(0xFF8B6CF0), // lavanda
    Color(0xFF12A872), // verde
    Color(0xFFC46BC0), // malva
    Color(0xFF7FAE3A), // lima
    Color(0xFF4B50CF), // índigo
    Color(0xFF64748B), // pizarra
    Color(0xFFFF8A3D), // naranja
    Color(0xFFE8B41A), // amarillo
    Color(0xFFF0616D), // coral
    Color(0xFFF06CA8), // rosa
    Color(0xFF2CC9A7), // menta
    Color(0xFF38B6F1), // cielo
    Color(0xFFA9744F), // café
    Color(0xFFA33BD6), // violeta
  ];

  /// Si la app está en oscuro: los mismos colores, con otro tono.
  static bool dark = false;

  /// El color ajustado al fondo: más claro sobre negro, más hondo sobre blanco.
  static Color tone(Color color) {
    final hsl = HSLColor.fromColor(color);
    return dark ? hsl.withLightness(hsl.lightness.clamp(.58, .78)).toColor() : hsl.withLightness(hsl.lightness.clamp(.30, .60)).toColor();
  }

  /// La paleta anterior, en el mismo orden: quien ya había elegido un color ve
  /// el que lo reemplaza, sin tocar lo guardado.
  static const _previous = <int>[0xFFFFA000, 0xFF1E6BFF, 0xFFB65CFF, 0xFF0A9E64, 0xFFFF5A5F, 0xFF00A7C4, 0xFFFF7A1A, 0xFF6B7A99];

  static Color _current(int value) {
    final index = _previous.indexOf(value);
    return index == -1 ? Color(value) : palette[index];
  }

  /// Iconos que se pueden elegir.
  static const icons = <String, IconData>{
    'work': Icons.work_rounded,
    'study': Icons.school_rounded,
    'leisure': Icons.sports_esports_rounded,
    'home': Icons.home_rounded,
    'health': Icons.favorite_rounded,
    'sport': Icons.fitness_center_rounded,
    'social': Icons.people_alt_rounded,
    'money': Icons.savings_rounded,
    'creative': Icons.palette_rounded,
    'travel': Icons.flight_rounded,
    'reading': Icons.menu_book_rounded,
    'other': Icons.label_rounded,
  };

  static final Map<String, CategoryPreference> _chosen = {};

  static String _key(String name) => name.trim().toLowerCase();

  /// Guarda lo que eligió el usuario para cada categoría.
  static void configure(Iterable<CategoryPreference> categories) {
    _chosen
      ..clear()
      ..addEntries(categories.map((category) => MapEntry(_key(category.name), category)));
  }

  static String _plain(String text) {
    const from = 'áéíóúüñ';
    const to = 'aeiouun';
    final buffer = StringBuffer();
    for (final char in text.toLowerCase().split('')) {
      final index = from.indexOf(char);
      buffer.write(index == -1 ? char : to[index]);
    }
    return buffer.toString();
  }

  /// Color por defecto según el nombre (las categorías iniciales tienen el suyo).
  static Color defaultColor(String? name) {
    final value = _plain(name ?? '');
    if (value.contains('trab')) return palette[0];
    if (value.contains('estud') || value.contains('univ')) return palette[1];
    if (value.contains('ocio') || value.contains('recre')) return palette[2];
    if (value.contains('deber') || value.contains('casa') || value.contains('hogar')) return palette[3];
    if (value.contains('salud') || value.contains('person')) return palette[5];
    if (value.isEmpty) return palette[7];
    final hash = value.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
    return palette[4 + hash % 4];
  }

  /// Icono por defecto según el nombre.
  static String defaultIcon(String? name) {
    final value = _plain(name ?? '');
    if (value.contains('trab')) return 'work';
    if (value.contains('estud') || value.contains('univ')) return 'study';
    if (value.contains('ocio') || value.contains('recre') || value.contains('jueg')) return 'leisure';
    if (value.contains('deber') || value.contains('casa') || value.contains('hogar')) return 'home';
    if (value.contains('salud')) return 'health';
    if (value.contains('deport') || value.contains('gim')) return 'sport';
    if (value.contains('lectur') || value.contains('leer')) return 'reading';
    return 'other';
  }

  /// El color y el icono de una categoría que aún puede no estar guardada.
  static Color colorFor(CategoryPreference category) => tone(rawColorFor(category));

  /// El color elegido, sin ajustar (para guardarlo).
  static Color rawColorFor(CategoryPreference category) => category.colorValue == null ? defaultColor(category.name) : _current(category.colorValue!);

  static IconData iconFor(CategoryPreference category) => icons[category.icon ?? defaultIcon(category.name)] ?? Icons.label_rounded;

  static Color colorOf(String? name) {
    final chosen = name == null ? null : _chosen[_key(name)]?.colorValue;
    return tone(chosen == null ? defaultColor(name) : _current(chosen));
  }

  static IconData iconOf(String? name) {
    final chosen = name == null ? null : _chosen[_key(name)]?.icon;
    return icons[chosen ?? defaultIcon(name)] ?? Icons.label_rounded;
  }
}

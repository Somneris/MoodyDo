// Qué hace: Reglas de las categorías: valores iniciales, reparto automático de
//   porcentajes para sumar 100 y límites de categorías activas.
// Usado por: demo/month_scenario.dart, pantallas/s10_cuenta/categorias.dart,
//   pantallas/s10_cuenta/configuracion_inicial.dart,
//   pantallas/s10_cuenta/preferencias.dart, state/app_controller.dart
// Depende de: models/category.dart
// Notas: Dart puro. Devuelve listas nuevas; no guarda nada.
import '../models/category.dart';

class CategoryRules {
  CategoryRules._();

  static const minActive = 3;
  static const maxActive = 10;

  /// Parte que recibe de entrada una categoría nueva.
  static const newCategoryShare = 10;

  static const defaultNames = [
    'Trabajo',
    'Estudio',
    'Ocio y recreación',
    'Deberes personales',
  ];

  /// Propuesta inicial: reparto parejo que el usuario adapta a su vida.
  static List<CategoryPreference> defaults() => _withShares(
    [for (final name in defaultNames) CategoryPreference(name: name, sharePercent: 0)],
    const [25, 25, 25, 25],
  );

  static List<CategoryPreference> active(List<CategoryPreference> categories) =>
      categories.where((category) => !category.archived).toList();

  /// Fija el porcentaje de [name] y ajusta las demás activas en proporción a lo
  /// que tenían, para que el total siga en 100.
  static List<CategoryPreference> setShare(
    List<CategoryPreference> categories,
    String name,
    int percent,
  ) {
    final actives = active(categories);
    final target = _find(actives, name);
    if (target == null || actives.length < 2) return categories;
    final value = percent.clamp(0, 100);
    final others = actives.where((category) => category.name != target.name).toList();
    final shares = _distribute(
      100 - value,
      [for (final other in others) other.sharePercent],
    );
    final byName = {
      target.name: value,
      for (var i = 0; i < others.length; i++) others[i].name: shares[i],
    };
    return [
      for (final category in categories)
        byName.containsKey(category.name)
            ? category.copyWith(sharePercent: byName[category.name])
            : category,
    ];
  }

  /// Añade una categoría (o reactiva una archivada con ese nombre). Devuelve
  /// `null` si el nombre está vacío, ya está activa o se superó el máximo.
  static List<CategoryPreference>? add(
    List<CategoryPreference> categories,
    String rawName,
  ) {
    final name = rawName.trim();
    if (name.isEmpty || active(categories).length >= maxActive) return null;
    final existing = _find(categories, name);
    if (existing != null && !existing.archived) return null;
    final next = existing == null
        ? [...categories, CategoryPreference(name: name, sharePercent: 0)]
        : [
            for (final category in categories)
              category.name == existing.name
                  ? category.copyWith(archived: false, sharePercent: 0)
                  : category,
          ];
    return setShare(next, existing?.name ?? name, newCategoryShare);
  }

  /// Archiva una categoría y reparte su porcentaje. Devuelve `null` si dejaría
  /// menos de [minActive] activas.
  static List<CategoryPreference>? archive(
    List<CategoryPreference> categories,
    String name,
  ) {
    final actives = active(categories);
    final target = _find(actives, name);
    if (actives.length <= minActive || target == null) return null;
    final others = actives.where((category) => category.name != target.name).toList();
    final shares = _distribute(100, [for (final other in others) other.sharePercent]);
    final byName = {
      for (var i = 0; i < others.length; i++) others[i].name: shares[i],
    };
    return [
      for (final category in categories)
        if (category.name == target.name)
          category.copyWith(archived: true, sharePercent: 0)
        else if (byName.containsKey(category.name))
          category.copyWith(sharePercent: byName[category.name])
        else
          category,
    ];
  }

  /// Comprueba las reglas; devuelve un mensaje o `null` si es válido.
  static String? validate(List<CategoryPreference> categories) {
    final actives = active(categories);
    if (actives.length < minActive) return 'Necesitas al menos $minActive categorías.';
    if (actives.length > maxActive) return 'Puedes tener hasta $maxActive categorías.';
    final total = actives.fold<int>(0, (sum, category) => sum + category.sharePercent);
    return total == 100 ? null : 'Los porcentajes deben sumar 100 %.';
  }

  /// Busca por nombre sin distinguir mayúsculas.
  static CategoryPreference? _find(List<CategoryPreference> categories, String name) {
    final key = name.trim().toLowerCase();
    for (final category in categories) {
      if (category.name.trim().toLowerCase() == key) return category;
    }
    return null;
  }

  static List<CategoryPreference> _withShares(
    List<CategoryPreference> categories,
    List<int> shares,
  ) => [
    for (var i = 0; i < categories.length; i++)
      categories[i].copyWith(sharePercent: shares[i]),
  ];

  /// Reparte [total] en proporción a [weights] con enteros que suman
  /// exactamente [total] (método del mayor resto). Si todos los pesos son 0 el
  /// reparto es parejo.
  static List<int> _distribute(int total, List<int> weights) {
    if (weights.isEmpty) return const [];
    final sum = weights.fold<int>(0, (acc, weight) => acc + weight);
    final exact = [
      for (final weight in weights)
        sum == 0 ? total / weights.length : total * weight / sum,
    ];
    final shares = [for (final value in exact) value.floor()];
    var left = total - shares.fold<int>(0, (acc, share) => acc + share);
    final order = List.generate(weights.length, (i) => i)
      ..sort((a, b) => (exact[b] - shares[b]).compareTo(exact[a] - shares[a]));
    for (final index in order) {
      if (left <= 0) break;
      shares[index]++;
      left--;
    }
    return shares;
  }
}

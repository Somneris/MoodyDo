// Qué hace: Sistema visual: colores, tipografía, superficies y tema claro y oscuro.
// Usado por: main.dart, motion/completion_burst.dart, motion/fly_to_target.dart,
//   screens/algorithm_tour_screen.dart, screens/calendar_screen.dart,
//   screens/category_detail_screen.dart, screens/flows.dart,
//   screens/home_screen.dart, screens/indicator_pages.dart,
//   screens/lists_screen.dart, screens/notes_screen.dart,
//   screens/onboarding_screen.dart, screens/profile_screen.dart,
//   screens/quick_lists_screen.dart, screens/session_gate.dart,
//   screens/settings_screen.dart, screens/shell_screen.dart,
//   screens/streak_screen.dart, screens/tutorial_screen.dart,
//   screens/welcome_screen.dart, widgets/achievement_celebration.dart,
//   widgets/activity_list_sheet.dart, widgets/ambient_background.dart,
//   widgets/app_header.dart, widgets/bottom_nav.dart,
//   widgets/category_share_editor.dart, widgets/completion_dialog.dart,
//   widgets/daily_check_in.dart, widgets/day_timeline.dart,
//   widgets/demo_seed_section.dart, widgets/energy_ring.dart,
//   widgets/field_circles.dart, widgets/home_components.dart,
//   widgets/input_bar.dart, widgets/leaf_logo.dart, widgets/light_stage.dart,
//   widgets/month_agenda.dart, widgets/moody_badge.dart,
//   widgets/moody_dialogs.dart, widgets/moody_leaf.dart,
//   widgets/notifications_panel.dart, widgets/plan_cards.dart,
//   widgets/plan_conversation.dart, widgets/preference_editors.dart,
//   widgets/progress_parts.dart, widgets/routine_editor.dart,
//   widgets/session_scaffold.dart, widgets/sheets.dart, widgets/sync_section.dart,
//   widgets/task_fields.dart, widgets/task_sheets.dart, widgets/ui_kit.dart,
//   widgets/why_sheet.dart
// Depende de: nada del proyecto (Dart puro o solo Flutter)
import 'package:flutter/material.dart';

/// -----------------------------------------------------------------------
/// SISTEMA VISUAL DE MOODYDO
///
/// Dirección: blanco, mucho aire y tipografía redondeada con peso. El color
/// vivo se reserva para la acción principal de cada pantalla y para los
/// estados (prioridad, completado, aviso). Azul y verde son la identidad.
/// Las tarjetas son simples, con una sombra suave; el relieve se usa solo en
/// lo que debe destacar, como el botón principal.
/// -----------------------------------------------------------------------

/// Acentos de marca. Funcionan sobre fondo oscuro y claro.
class AppColors {
  AppColors._();

  static const Color electricBlue = Color(0xFF1E6BFF);
  static const Color blueShade = Color(0xFF1450C8);
  static const Color blue = Color(0xFF3B82F6);
  static const Color cyan = Color(0xFF12B5D0);
  static const Color leaf = Color(0xFF12C27E);
  static const Color leafDeep = Color(0xFF0A9E64);
  static const Color flame = Color(0xFFFF7A1A);
  static const Color amber = Color(0xFFFFB020);
  static const Color red = Color(0xFFF5475B);

  // Alias semánticos usados por los componentes.
  static const Color blueDeep = electricBlue;
  static const Color green = leaf;
  static const Color greenDeep = leafDeep;
  static const Color priorityRed = red;
  static const Color priorityOrange = Color(0xFFFFA24D);
  static const Color priorityHigh = red;
  static const Color priorityMedium = priorityOrange;
  static const Color priorityLow = leaf;
  static const Color moodHappy = leaf;
  static const Color moodNeutral = Color(0xFF98A2B3);
  static const Color moodFun = cyan;
  static const Color aiBadge = cyan;

  static Color priority(int? importance) => switch (importance) {
    3 => priorityHigh,
    2 => priorityMedium,
    1 => priorityLow,
    _ => moodNeutral,
  };
}

/// Colores dependientes del tema (superficies, texto y luz ambiental).
@immutable
class MoodyColors extends ThemeExtension<MoodyColors> {
  const MoodyColors({
    required this.background,
    required this.backgroundDeep,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceSunken,
    required this.stroke,
    required this.shadow,
    required this.highlight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.glowBlue,
    required this.glowCyan,
    required this.isDark,
  });

  final Color background;
  final Color backgroundDeep;
  final Color surface;
  final Color surfaceRaised;
  final Color surfaceSunken;
  final Color stroke;
  final Color shadow;
  final Color highlight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color glowBlue;
  final Color glowCyan;
  final bool isDark;

  static const dark = MoodyColors(
    background: Color(0xFF050C18),
    backgroundDeep: Color(0xFF02060D),
    surface: Color(0xFF0B1829),
    surfaceRaised: Color(0xFF102136),
    surfaceSunken: Color(0xFF07111F),
    stroke: Color(0x387FB2E5),
    shadow: Color(0x00000000),
    highlight: Color(0x14FFFFFF),
    textPrimary: Color(0xFFEAF2FF),
    textSecondary: Color(0xFFADC0D9),
    textMuted: Color(0xFF7189A8),
    glowBlue: Color(0xFF173F95),
    glowCyan: Color(0xFF0F7F9E),
    isDark: true,
  );

  static const light = MoodyColors(
    background: Color(0xFFFFFFFF),
    backgroundDeep: Color(0xFFF2F4F7),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFF8F9FB),
    surfaceSunken: Color(0xFFF2F4F7),
    stroke: Color(0xFFEAECF0),
    shadow: Color(0x14182E4D),
    highlight: Color(0x00FFFFFF),
    textPrimary: Color(0xFF101828),
    textSecondary: Color(0xFF475467),
    textMuted: Color(0xFF98A2B3),
    glowBlue: Color(0xFFCFE0FF),
    // En claro, el segundo campo de luz es verde (degradados azul y verde).
    glowCyan: Color(0xFFCDF5E3),
    isDark: false,
  );

  @override
  MoodyColors copyWith() => this;

  @override
  MoodyColors lerp(MoodyColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return MoodyColors(
      background: c(background, other.background),
      backgroundDeep: c(backgroundDeep, other.backgroundDeep),
      surface: c(surface, other.surface),
      surfaceRaised: c(surfaceRaised, other.surfaceRaised),
      surfaceSunken: c(surfaceSunken, other.surfaceSunken),
      stroke: c(stroke, other.stroke),
      shadow: c(shadow, other.shadow),
      highlight: c(highlight, other.highlight),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textMuted: c(textMuted, other.textMuted),
      glowBlue: c(glowBlue, other.glowBlue),
      glowCyan: c(glowCyan, other.glowCyan),
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension MoodyThemeContext on BuildContext {
  MoodyColors get moody =>
      Theme.of(this).extension<MoodyColors>() ?? MoodyColors.dark;
}

class AppSurfaces {
  AppSurfaces._();

  /// Tarjeta simple: color sólido con una sombra suave. En oscuro, donde la
  /// sombra no se ve, la separa un contorno tenue. [outlined] añade contorno
  /// también en claro.
  static BoxDecoration raised(
    BuildContext context, {
    double radius = 18,
    Color? color,
    double depth = 4,
    Color? shadowColor,
    bool outlined = false,
  }) {
    final moody = context.moody;
    return BoxDecoration(
      color: color ?? moody.surface,
      borderRadius: BorderRadius.circular(radius),
      border: outlined ? Border.all(color: moody.stroke) : null,
      boxShadow: depth <= 0
          ? null
          : [
              BoxShadow(
                color: shadowColor ?? moody.shadow,
                blurRadius: depth * 4,
                offset: Offset(0, depth),
              ),
            ],
    );
  }

  /// Superficie hundida para pistas, campos y contenedores secundarios.
  static BoxDecoration sunken(BuildContext context, {double radius = 14}) =>
      BoxDecoration(
        color: context.moody.surfaceSunken,
        borderRadius: BorderRadius.circular(radius),
      );

  /// Chip tonal: fondo del color del acento con baja opacidad.
  static BoxDecoration tonal(Color accent, {double radius = 999, double alpha = 0.16}) =>
      BoxDecoration(
        color: accent.withValues(alpha: alpha),
        borderRadius: BorderRadius.circular(radius),
      );
}

class AppGradients {
  AppGradients._();

  static const LinearGradient leaf = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5BE6A3), AppColors.leafDeep],
  );

  static const LinearGradient progress = LinearGradient(
    colors: [AppColors.leafDeep, AppColors.leaf, Color(0xFF7CF0C0)],
  );

  static const LinearGradient electric = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5AA2FF), Color(0xFF2E6FE0)],
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData light({String? fontFamily}) =>
      _theme(MoodyColors.light, Brightness.light, fontFamily);

  static ThemeData dark({String? fontFamily}) =>
      _theme(MoodyColors.dark, Brightness.dark, fontFamily);

  static ThemeData _theme(
    MoodyColors moody,
    Brightness brightness,
    String? fontFamily,
  ) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.electricBlue,
          brightness: brightness,
        ).copyWith(
          primary: moody.isDark ? AppColors.blue : AppColors.electricBlue,
          onPrimary: Colors.white,
          secondary: AppColors.leaf,
          onSecondary: Colors.white,
          tertiary: AppColors.cyan,
          error: AppColors.red,
          surface: moody.surface,
          onSurface: moody.textPrimary,
          onSurfaceVariant: moody.textSecondary,
          surfaceContainerLowest: moody.surfaceSunken,
          surfaceContainerLow: moody.surfaceSunken,
          surfaceContainer: moody.surface,
          surfaceContainerHigh: moody.surfaceRaised,
          surfaceContainerHighest: moody.surfaceRaised,
          outline: moody.stroke,
          outlineVariant: moody.stroke,
          inverseSurface: moody.isDark
              ? const Color(0xFFE5EEFB)
              : const Color(0xFF101828),
          onInverseSurface: moody.isDark
              ? const Color(0xFF101828)
              : const Color(0xFFEAF2FF),
        );
    final family = fontFamily ?? AppText.fontFamily;
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      fontFamily: family,
      scaffoldBackgroundColor: moody.background,
      extensions: [moody],
    );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(22));
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: moody.textPrimary,
        displayColor: moody.textPrimary,
        fontFamily: family,
      ),
      iconTheme: IconThemeData(color: moody.textSecondary),
      dialogTheme: DialogThemeData(
        backgroundColor: moody.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
        titleTextStyle: AppText.cardTitle.copyWith(
          color: moody.textPrimary,
          fontFamily: family,
        ),
        contentTextStyle: AppText.body.copyWith(
          color: moody.textSecondary,
          fontFamily: family,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: moody.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: moody.backgroundDeep.withValues(alpha: 0.6),
        showDragHandle: true,
        dragHandleColor: moody.textMuted,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      cardTheme: CardThemeData(
        color: moody.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: moody.surfaceSunken,
        selectedColor: AppColors.electricBlue.withValues(alpha: 0.24),
        side: BorderSide(color: moody.stroke),
        labelStyle: AppText.caption.copyWith(color: moody.textPrimary),
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: moody.surfaceSunken,
        hintStyle: AppText.body.copyWith(color: moody.textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: moody.stroke),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: moody.stroke),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.electricBlue,
          foregroundColor: Colors.white,
          textStyle: AppText.pill.copyWith(fontFamily: family),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: AppText.pill.copyWith(fontFamily: family),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: moody.textPrimary,
          side: BorderSide(color: moody.stroke),
          shape: const StadiumBorder(),
          textStyle: AppText.pill.copyWith(fontFamily: family),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.leaf,
        thumbColor: AppColors.leaf,
        inactiveTrackColor: moody.surfaceSunken,
        overlayColor: AppColors.leaf.withValues(alpha: 0.16),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : moody.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.leafDeep
              : moody.surfaceSunken,
        ),
      ),
      dividerTheme: DividerThemeData(color: moody.stroke, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        // Por encima de la barra de creación y de la navegación: no las tapa.
        insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 150),
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: AppText.body.copyWith(
          color: scheme.onInverseSurface,
          fontFamily: family,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: moody.surface,
        shape: shape,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: moody.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
      ),
    );
  }
}

class AppMotion {
  AppMotion._();

  static Duration duration(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

class AppText {
  AppText._();

  /// Nunito va incluida en la app (ver `pubspec.yaml`): funciona sin conexión.
  static const String fontFamily = 'Nunito';

  static const TextStyle brand = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.2,
  );

  static const TextStyle greetingSmall = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle headline = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w900,
    height: 1.15,
    letterSpacing: -0.3,
  );

  static const TextStyle metric = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    height: 1,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.1,
  );

  static const TextStyle cardTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
  );

  static const TextStyle body = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle pill = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w800,
  );
}

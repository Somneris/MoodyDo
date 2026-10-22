import 'package:flutter/material.dart';

/// -----------------------------------------------------------------------
/// SISTEMA VISUAL DE MOODYDO
///
/// Dirección: azul profundo atmosférico, luz azul/cian, hoja verde como
/// marca y acentos cálidos solo cuando aportan significado (racha,
/// prioridad). Las superficies usan una sombra plana de un único color con
/// un pequeño desplazamiento vertical, sin desenfoques ni bordes gruesos.
/// -----------------------------------------------------------------------

/// Acentos de marca. Funcionan sobre fondo oscuro y claro.
class AppColors {
  AppColors._();

  static const Color electricBlue = Color(0xFF3D8BFF);
  static const Color blue = Color(0xFF4FA3FF);
  static const Color cyan = Color(0xFF4FD1E8);
  static const Color leaf = Color(0xFF3FD68F);
  static const Color leafDeep = Color(0xFF1FAE73);
  static const Color flame = Color(0xFFFF8A3D);
  static const Color amber = Color(0xFFFFC24D);
  static const Color red = Color(0xFFFF5A6A);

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
  static const Color moodNeutral = Color(0xFF8FA6C2);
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
    background: Color(0xFF07152A),
    backgroundDeep: Color(0xFF040B18),
    surface: Color(0xFF0E223B),
    surfaceRaised: Color(0xFF142C4A),
    surfaceSunken: Color(0xFF0A1A2E),
    stroke: Color(0x2E7FB2E5),
    shadow: Color(0xFF030A16),
    highlight: Color(0x14FFFFFF),
    textPrimary: Color(0xFFEAF2FF),
    textSecondary: Color(0xFFADC0D9),
    textMuted: Color(0xFF7189A8),
    glowBlue: Color(0xFF1C4FB8),
    glowCyan: Color(0xFF138FB0),
    isDark: true,
  );

  static const light = MoodyColors(
    background: Color(0xFFEAF2FB),
    backgroundDeep: Color(0xFFDCE8F6),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFF6FAFF),
    surfaceSunken: Color(0xFFE6EEF8),
    stroke: Color(0xFFD3E0EF),
    shadow: Color(0xFFC7D7EA),
    highlight: Color(0x00FFFFFF),
    textPrimary: Color(0xFF0E2340),
    textSecondary: Color(0xFF46607F),
    textMuted: Color(0xFF7A8FA9),
    glowBlue: Color(0xFF9CC2FF),
    glowCyan: Color(0xFF9FE6F2),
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

  /// Superficie elevada: color sólido con un brillo superior muy tenue y
  /// una sombra plana desplazada [depth] píxeles.
  static BoxDecoration raised(
    BuildContext context, {
    double radius = 20,
    Color? color,
    double depth = 4,
    Color? shadowColor,
    bool outlined = false,
  }) {
    final moody = context.moody;
    final base = color ?? moody.surface;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.alphaBlend(moody.highlight, base), base],
        stops: const [0, 0.45],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: outlined ? Border.all(color: moody.stroke) : null,
      boxShadow: depth <= 0
          ? null
          : [
              BoxShadow(
                color: shadowColor ?? moody.shadow,
                blurRadius: 0,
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
          onSecondary: const Color(0xFF04261A),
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
              : const Color(0xFF0E2340),
          onInverseSurface: moody.isDark
              ? const Color(0xFF0E2340)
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

  static const String fontFamily = 'Outfit';

  static const TextStyle brand = TextStyle(
    fontFamily: fontFamily,
    fontSize: 27,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
  );

  static const TextStyle greetingSmall = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle headline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 26,
    fontWeight: FontWeight.w600,
    height: 1.15,
    letterSpacing: 0,
  );

  static const TextStyle metric = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 19,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle cardTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16.5,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w500,
    height: 1.35,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle pill = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );
}

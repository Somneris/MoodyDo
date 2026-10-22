import 'package:flutter/material.dart';

/// -----------------------------------------------------------------------
/// PALETA
/// Azul = confianza / organización / estabilidad
/// Verde = progreso / bienestar / equilibrio
/// Un toque amarillento en el fondo para que el degradado se sienta cálido
/// y "vivo" en vez de frío.
/// -----------------------------------------------------------------------
class AppColors {
  AppColors._();

  // Texto
  static const Color textPrimary = Color(0xFF19343A);
  static const Color textSecondary = Color(0xFF4F686E);
  static const Color textMuted = Color(0xFF74878C);

  // Marca
  static const Color blue = Color(0xFF55C5D8);
  static const Color blueDeep = Color(0xFF218EA5);
  static const Color green = Color(0xFF78D99B);
  static const Color greenDeep = Color(0xFF329B61);
  static const Color amber = Color(0xFFB78126);
  static const Color flame = Color(0xFFE97843);
  static const Color priorityOrange = Color(0xFFE17D39);
  static const Color priorityRed = Color(0xFFD95768);
  static const Color warmGlow = Color(0xFFE5B84D);

  // Fondo (degradado principal de toda la app)
  static const Color bgTop = Color(0xFFFCFEFD);
  static const Color bgMid = Color(0xFFF5FBF8);
  static const Color bgBottom = Color(0xFFF2FAFC);

  // Glass
  static const Color glassFill = Color(0xE8FFFFFF);
  static const Color glassFillStrong = Color(0xF5FFFFFF);
  static const Color glassBorder = Color(0x263A5D63);
  static const Color glassShadow = Color(0x170D3940);

  // Estados / chips
  static const Color priorityHigh = priorityRed;
  static const Color priorityMedium = priorityOrange;
  static const Color priorityLow = green;
  static const Color moodHappy = Color(0xFF329B61);
  static const Color moodNeutral = Color(0xFF74878C);
  static const Color moodFun = Color(0xFF218EA5);

  static const Color aiBadge = Color(0xFF218EA5);

  static Color shadow(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0x55000000)
      : const Color(0x26329B61);
}

class AppSurfaces {
  AppSurfaces._();

  static BoxDecoration raised(
    BuildContext context, {
    double radius = 14,
    Color? color,
    double depth = 3,
  }) => BoxDecoration(
    color: color ?? Theme.of(context).colorScheme.surface,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: [
      BoxShadow(
        color: AppColors.shadow(context),
        blurRadius: 0,
        offset: Offset(0, depth),
      ),
    ],
  );
}

class AppGradients {
  AppGradients._();

  /// Fondo blanco con matices frescos de verde y turquesa.
  static const LinearGradient background = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.bgTop, AppColors.bgMid, AppColors.bgBottom],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient blueGreen = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.blue, AppColors.green],
  );

  static const LinearGradient sendButton = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.blueDeep, AppColors.green],
  );

  static LinearGradient leaf = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      AppColors.green.withValues(alpha: 0.9),
      AppColors.blue.withValues(alpha: 0.55),
    ],
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData light({String? fontFamily}) =>
      _theme(brightness: Brightness.light, fontFamily: fontFamily);

  static ThemeData dark({String? fontFamily}) =>
      _theme(brightness: Brightness.dark, fontFamily: fontFamily);

  static ThemeData _theme({
    required Brightness brightness,
    String? fontFamily,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.greenDeep,
      brightness: brightness,
      surface: brightness == Brightness.light
          ? const Color(0xFFFAFCFB)
          : const Color(0xFF172327),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      fontFamily: fontFamily ?? AppText.fontFamily,
      scaffoldBackgroundColor: scheme.surface,
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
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

  static const TextStyle greetingSmall = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle headline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 30,
    fontWeight: FontWeight.w800,
    height: 1.15,
    letterSpacing: 0,
  );

  static const TextStyle cardTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 1.3,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle pill = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w700,
  );
}

/// Superficie sólida elevada con una sombra geométrica breve.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.padding = const EdgeInsets.all(18),
    this.strong = false,
    this.margin,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsets padding;
  final bool strong;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: AppSurfaces.raised(
        context,
        radius: borderRadius,
        color: Theme.of(context).colorScheme.surface,
        depth: 4,
      ),
      child: child,
    );
  }
}

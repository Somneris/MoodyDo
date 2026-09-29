import 'dart:ui';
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
  static const Color textPrimary = Color(0xFF13324F); // navy oscuro
  static const Color textSecondary = Color(0xFF5C7A93);
  static const Color textMuted = Color(0xFF8CA3B7);

  // Marca
  static const Color blue = Color(0xFF2F7AE5);
  static const Color blueDeep = Color(0xFF1B5FD1);
  static const Color green = Color(0xFF34C77B);
  static const Color greenDeep = Color(0xFF1FA866);
  static const Color amber = Color(0xFFFFB454);
  static const Color flame = Color(0xFFFF9E4A);

  // Fondo (degradado principal de toda la app)
  static const Color bgTop = Color(0xFFEFF7EF); // verde muy claro
  static const Color bgMid = Color(0xFFE7F1FA); // azul muy claro
  static const Color bgBottom = Color(0xFFFBF6E6); // amarillo crema

  // Glass
  static Color glassFill = Colors.white.withValues(alpha: 0.55);
  static Color glassFillStrong = Colors.white.withValues(alpha: 0.72);
  static Color glassBorder = Colors.white.withValues(alpha: 0.65);
  static Color glassShadow = const Color(0xFF9FB8CE).withValues(alpha: 0.25);

  // Estados / chips
  static const Color priorityHigh = Color(0xFF2FBE72);
  static const Color priorityMedium = Color(0xFF57C98A);
  static const Color priorityLow = Color(0xFF8CD8AE);
  static const Color moodHappy = Color(0xFF34C77B);
  static const Color moodNeutral = Color(0xFF9AAAB8);
  static const Color moodFun = Color(0xFF2F7AE5);

  static const Color aiBadge = Color(0xFF3E8BFF);
}

class AppGradients {
  AppGradients._();

  /// Fondo global: verde -> azul -> amarillo suave, tipo "mesh gradient".
  static const LinearGradient background = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      AppColors.bgTop,
      AppColors.bgMid,
      AppColors.bgBottom,
    ],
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

class AppText {
  AppText._();

  static const String fontFamily = 'SF Pro Display';

  static const TextStyle greetingSmall = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.blue,
  );

  static const TextStyle headline = TextStyle(
    fontFamily: fontFamily,
    fontSize: 30,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
    height: 1.15,
    letterSpacing: -0.4,
  );

  static const TextStyle cardTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 1.3,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    color: AppColors.textMuted,
  );

  static const TextStyle pill = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );
}

/// Envoltorio "liquid glass": blur + relleno translúcido + borde suave +
/// sombra difusa. Es la base visual de casi todas las tarjetas del diseño.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.padding = const EdgeInsets.all(18),
    this.blur = 22,
    this.strong = false,
    this.margin,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsets padding;
  final double blur;
  final bool strong;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.glassShadow,
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: strong ? AppColors.glassFillStrong : AppColors.glassFill,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(color: AppColors.glassBorder, width: 1.2),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: strong ? 0.55 : 0.35),
                  Colors.white.withValues(alpha: 0.05),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

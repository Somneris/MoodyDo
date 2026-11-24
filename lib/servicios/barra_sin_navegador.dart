// Qué hace: La barra de estado fuera del navegador: no hace nada.
// Usado por: punto de entrada
// Depende de: nada del proyecto (Dart puro o solo Flutter)
import 'dart:ui';

void paintBrowserBar(Color color, Color below) {}

/// Hay una barra del teléfono que toma el color de la página.
bool hasBrowserBar() => false;

/// Lo que tapa la barra de estado del teléfono (solo en la web).
double browserTopInset() => 0;

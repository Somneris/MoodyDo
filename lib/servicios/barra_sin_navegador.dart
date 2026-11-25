// Qué hace: La barra de estado fuera del navegador: no hace nada.
// Usado por: punto de entrada
// Depende de: nada del proyecto (Dart puro o solo Flutter)
void paintBrowserBar() {}

void prepareBrowserPage() {}

void addBrowserPanListener(void Function() listener) {}

void removeBrowserPanListener(void Function() listener) {}

/// Cuánto subió el navegador la página al abrir el teclado.
double browserPan() => 0;

/// Lo que tapa la barra de estado del teléfono (solo en la web).
double browserTopInset() => 0;

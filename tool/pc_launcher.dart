// Qué hace: La versión para PC: sirve la web compilada desde este mismo equipo y la
//   abre en su propia ventana.
// Notas: `dart compile exe tool/pc_launcher.dart -o MoodyDo.exe`, junto a `app/`.
//   Siempre usa el mismo puerto: los datos locales dependen de él.
import 'dart:io';

const _port = 8642;
const _types = {
  'html': 'text/html; charset=utf-8', 'js': 'text/javascript; charset=utf-8', 'mjs': 'text/javascript; charset=utf-8', 'json': 'application/json', 'wasm': 'application/wasm',
  'css': 'text/css', 'png': 'image/png', 'jpg': 'image/jpeg', 'svg': 'image/svg+xml', 'ico': 'image/x-icon', 'wav': 'audio/wav', 'mp3': 'audio/mpeg', 'ttf': 'font/ttf', 'otf': 'font/otf', 'woff2': 'font/woff2',
};

Future<void> main() async {
  final home = File(Platform.resolvedExecutable).parent.path;
  final app = Directory('$home${Platform.pathSeparator}app');
  if (!app.existsSync()) {
    stderr.writeln('No encuentro la carpeta "app" junto a MoodyDo.exe. Copia la carpeta completa.');
    stdin.readLineSync();
    return;
  }
  HttpServer? server;
  try {
    // Solo este equipo.
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, _port);
  } on SocketException {
    // Ya está abierta: solo se muestra.
  }
  server?.listen((request) => _serve(request, app));
  await _open('http://localhost:$_port/');
  if (server == null) return;
  stdout.writeln('MoodyDo está abierta. Cierra esta ventana cuando termines de usarla.');
}

Future<void> _serve(HttpRequest request, Directory app) async {
  final response = request.response;
  try {
    final segments = request.uri.pathSegments.where((s) => s.isNotEmpty && s != '.').toList();
    // Nada fuera de la carpeta: ni .. ni barras ni unidades.
    if (segments.any((s) => s == '..' || s.codeUnits.any(const {47, 58, 92}.contains))) {
      response.statusCode = HttpStatus.forbidden;
      return;
    }
    var file = File([app.path, ...segments].join(Platform.pathSeparator));
    if (segments.isEmpty || !file.existsSync()) file = File('${app.path}${Platform.pathSeparator}index.html');
    response.headers.set(HttpHeaders.contentTypeHeader, _types[file.path.split('.').last.toLowerCase()] ?? 'application/octet-stream');
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    await response.addStream(file.openRead());
  } catch (_) {
    try {
      response.statusCode = HttpStatus.internalServerError;
    } catch (_) {}
  } finally {
    await response.close().catchError((_) {});
  }
}

/// Como una app en Edge o Chrome; si no están, en el navegador.
Future<void> _open(String url) async {
  final roots = [Platform.environment['ProgramFiles(x86)'], Platform.environment['ProgramFiles'], Platform.environment['LOCALAPPDATA']].whereType<String>();
  for (final tail in [r'Microsoft\Edge\Application\msedge.exe', r'Google\Chrome\Application\chrome.exe']) {
    for (final root in roots) {
      final exe = File('$root${Platform.pathSeparator}$tail');
      if (!exe.existsSync()) continue;
      await Process.start(exe.path, ['--app=$url', '--window-size=460,920'], mode: ProcessStartMode.detached);
      return;
    }
  }
  await Process.start('cmd', ['/c', 'start', '', url], mode: ProcessStartMode.detached);
}

# MoodyDo

MoodyDo es una aplicación para organizar la agenda personal. La persona escribe lo que tiene que hacer en una frase, como lo diría normalmente ("estudiar mañana a las 9", "gimnasio de lunes a viernes"), y MoodyDo revisa su agenda, la importancia de cada actividad y su energía a lo largo del día para recomendarle dónde ubicarla. La persona siempre decide, y la aplicación le explica por qué recomienda cada opción.

Es el prototipo del trabajo de grado *Algoritmo de recomendación para planificar agendas personales según prioridades, energía, satisfacción y tiempo disponible*, de Ingeniería de Sistemas de la Universidad del Valle.

## Qué hace

- **Entiende lo que escribes.** Reconoce días, horas, rangos, duraciones, fechas límite y rutinas escritas en español, sin formularios largos.
- **Recomienda dónde y no una hora exacta.** Propone hasta tres lugares de la agenda (un día, una jornada y entre qué actividades) y la persona elige la hora.
- **Tiene en cuenta la energía.** Estima una curva de energía del día a partir del horario de sueño, las franjas productivas y lo que gastan las actividades completadas.
- **Avisa los cruces y propone cómo resolverlos.** Cuando una actividad se cruza con otra, con una rutina o con el sueño, lo dice y recomienda una salida.
- **Aprende del historial.** Por cada categoría recuerda cuánto duran de verdad las actividades, en qué jornadas se cumplen y cuánta energía gastan.
- **Funciona sin conexión.** Todo se guarda primero en el teléfono y se sincroniza con la nube cuando hay red.

El algoritmo es una heurística constructiva con una nota de 0 a 10 por pilares. No usa un modelo entrenado: funciona desde el primer día y siempre puede explicar sus recomendaciones. Está explicado en palabras, con sus reglas y ejemplos, en [docs/ALGORITMO.md](docs/ALGORITMO.md).

## Descargar

**[Descargar MoodyDo.apk](https://github.com/Somneris/MoodyDo/releases/latest/download/MoodyDo.apk)**

1. Abre el enlace desde el teléfono y descarga el archivo.
2. Ábrelo. Si Android lo pide, permite instalar aplicaciones de esta fuente.
3. Abre MoodyDo y sigue el tutorial.

Todas las versiones están en [Releases](https://github.com/Somneris/MoodyDo/releases).

## Ejecutar el código

Requisitos: Flutter 3.44 (Dart 3.12) y el Android SDK 36.

```powershell
flutter pub get
flutter run                                               # teléfono Android conectado
flutter run --dart-define=MOODYDO_DEMO_WEEK=true          # la semana de prueba, sin Firebase
flutter test                                              # pruebas automáticas
flutter build apk --release                               # APK para instalar
```

## Cómo está organizado

| Carpeta | Qué contiene |
| --- | --- |
| `lib/algoritmo/` | El algoritmo de recomendación, escrito en Dart sin depender de la interfaz. |
| `lib/modelos/` | Las estructuras de datos: actividad, perfil, energía. |
| `lib/servicios/` | Intérprete de texto, almacenamiento local, notificaciones y Firebase. |
| `lib/estado/` | El controlador que conecta las pantallas con el algoritmo y los datos. |
| `lib/sincronizacion/` | La cola de cambios y la sincronización con la nube. |
| `lib/pantallas/` y `lib/comun/` | Una carpeta por sección de la aplicación y los componentes compartidos. |
| `test/` | Pruebas automáticas del algoritmo, de la interfaz y de los datos. |
| `tool/` | Herramientas de apoyo: capturas, iconos, sonidos y encabezados de los archivos. |

Cada archivo empieza con un encabezado que dice qué hace, quién lo usa y de qué depende. [lib/MAPA.md](lib/MAPA.md) relaciona cada pantalla con su código.

## Documentación

- [docs/ALGORITMO.md](docs/ALGORITMO.md): el algoritmo, sus pilares, sus reglas y ejemplos.
- [docs/requisitos.md](docs/requisitos.md): las fichas de los requisitos funcionales y no funcionales.
- [docs/anteproyecto.pdf](docs/anteproyecto.pdf): el anteproyecto aprobado.
- [docs/manual/](docs/manual/index.html): el manual de diseño, con todas las secciones de la aplicación, sus flujos y capturas reales.
- [docs/flujos/](docs/flujos/): los flujos de decisión de la aplicación.

## Datos y seguridad

Los datos se guardan primero en el teléfono y se sincronizan con Cloud Firestore. Cada usuario tiene un documento con su perfil y dos colecciones:

```json
users/{uid}
{
  "profile": { "categories": [...], "sleepWindow": {...}, "productivePeriods": [...], "routines": [...], "history": {...} },
  "tasks/{id}": { "title", "type", "category", "importance", "satisfaction", "scheduledDate", "durationMinutes", "deadline", "isCompleted", "updatedAtMs", "deletedAtMs" },
  "dailyLogs/{fecha}": { "dateKey", "energy", "mood", "restMinutes", "updatedAt" }
}
```

Cada usuario solo puede leer y escribir sus propios datos (reglas de Firestore en [firestore.rules](firestore.rules)). Las contraseñas no se guardan en la base de datos: las administra Firebase Authentication.

## Autor

Santiago Reyes Rodríguez, Ingeniería de Sistemas, Universidad del Valle.

# MoodyDo

MoodyDo es una aplicación Flutter de planificación personal. Recomienda **cuándo** hacer cada tarea según las prioridades, la disponibilidad, la energía, las preferencias y los resultados anteriores de la persona.

Es el proyecto de Trabajo de Grado *"Algoritmo de recomendación para planificar agendas personales según prioridades, energía, satisfacción y tiempo disponible"* (Universidad del Valle). El algoritmo es **heurístico y explicable**: no usa IA generativa ni un modelo entrenado.

Este documento es el **informe de continuidad** del proyecto. Describe el estado verificado al **29 de octubre de 2026**, al cerrar el paso 10.

> **Flujo del producto:**
> 1. Elegir cómo entrar: cuenta o invitado.
> 2. Responder el cuestionario inicial, que crea el perfil heurístico.
> 3. Registrar la energía del día.
> 4. Crear una tarea o un evento.
> 5. Planificar la tarea y elegir entre hasta 3 alternativas.
> 6. Registrar el resultado y la retroalimentación.
> 7. El sistema adapta las recomendaciones y propone replanificar; los cambios solo se aplican con confirmación.
>
> El algoritmo **nunca cambia la agenda sin consentimiento** y la programación manual sigue disponible.

Referencias del repositorio (`lib/references/`):

- `MockupMoodyDo.jpeg`: mockup original, que es la referencia visual principal.
- `MoodyDoActual.jpeg`: captura de la versión anterior al paso 9.
- `Algoritmo_de_Planificación.pdf`: anteproyecto.

## Estado del MVP

| Pieza | Estado | Qué hace hoy |
| --- | --- | --- |
| 1. Perfil del usuario | **Completa** | Se crea con el cuestionario inicial y se edita en *Perfil*. Incluye disponibilidad, rutinas, energía percibida, concentración, distribución e historial. Se guarda solo en el dispositivo (invitado) o en local + Firestore (cuenta). |
| 2. Modelo de tarea | **Completa** | Distingue **tareas** (pueden no tener fecha, hora ni duración) de **eventos** (requieren fecha y hora). La fecha límite está separada del horario. Guarda el resultado, la retroalimentación y `updatedAt`. |
| 3. Modelo de energía | **Completa** | Registro diario de energía (una vez por día local), con desgaste por hora y costo por complejidad/ánimo. Alimenta la compatibilidad energética del día. |
| 4. Generador de espacios | **Completa** | Calcula ventanas libres según disponibilidad, rutinas y eventos y tareas con hora y duración conocidas, además de la duración, el horizonte de 14 días, el pasado y la fecha límite. |
| 5. Función de puntuación | **Completa** | Puntaje de 0 a 100 explicable con seis componentes. Las preferencias incluyen el historial aprendido y la energía percibida. |
| 6. Tres recomendaciones | **Completa** | Panel flotante con la esfera "planificando". Ofrece la mejor opción, alternativas en **otra franja u otro día** y la hora pedida por el usuario (válida, ajustada o imposible). Al elegir, la tarea vuela a su destino real tras un guardado exitoso. |
| 7. Retroalimentación y replanificación | **Completa** | Retroalimentación breve; aprendizaje acotado e idempotente; replanificación al posponer, interrumpir o crear un conflicto. Todo con confirmación; mover una tarea fija requiere autorización explícita. |

## Ejecutar la aplicación

Requisitos:

- Flutter 3.44 (Dart ^3.12).
- Para Android: Android SDK (este equipo tiene el SDK 36; ver el resultado de la compilación en [Resultados](#resultados-de-la-última-verificación-29-oct-2026)).
- Web se usa para desarrollo y verificación. Está fuera del alcance del anteproyecto; ver la [matriz de alcance](#requisitos-del-anteproyecto-y-estado-de-cumplimiento).

```powershell
flutter pub get
flutter run -d edge                                   # web (desarrollo)
flutter run                                           # dispositivo Android conectado
flutter run -d edge --dart-define=MOODYDO_DEMO=true   # demostración en memoria (sin Firebase)
flutter run --dart-define=MOODYDO_DEMO_ACCOUNT=<correo-demo>   # habilita "Cargar datos de demostración" en esa cuenta
flutter build web --release
flutter build apk --release                           # requiere Android SDK
```

> **Web en release con `channel-error ... FirebaseCoreHostApi.initializeCore`:** ocurrió durante el paso 9. La causa fue una caché de compilación con un registro de plugins web generado antes de añadir Firebase. La solución, verificada, es borrar `.dart_tool/flutter_build` (o ejecutar `flutter clean`) y volver a compilar.

## Pruebas

```powershell
flutter analyze
flutter test                                       # 168 pruebas
cd test/firestore_rules; npm install; npm test     # reglas de Firestore en el emulador (Java 11+)
```

| Archivo | Cubre |
| --- | --- |
| `available_slot_generator_test` | Duración, bloqueos de eventos y tareas (con hora y duración), tareas sin duración que no bloquean, rutinas, fechas límite, horizonte y casos ambiguos. |
| `slot_scorer_test` | Normalizaciones, pesos, energía, urgencia, preferencias, determinismo e invalidez. |
| `schedule_recommendation_engine_test` | Mejores 3 opciones, roles, propuesta válida, ajustada o imposible, propuesta en el pasado o tras la fecha límite, sin solapar reprogramables y alternativas sin duplicados. |
| `agenda_replanner_test` | Posponer, interrumpir, conflictos, tareas fijas nunca movidas, sin espacio viable y determinismo. |
| `profile_learning_test` | Primera muestra, duplicados, límites del aprendizaje y efecto acotado en el puntaje. |
| `app_controller_test` | Casos de uso principales: recomendar, retroalimentación, reabrir, replanificar, fallos de escritura y persistencia. |
| `session_test` | El invitado persiste en local y **no escribe en Firestore**; datos antiguos conservados; registro, cierre e inicio de sesión con **aislamiento entre cuentas**; contraseña errónea y recuperación; **migración del invitado sin duplicados** y conservación del perfil de la cuenta; **registro diario único por día**; tareas sin fecha/duración y eventos con fecha y hora obligatorias; fecha límite ≠ horario; pendientes agrupados; **carga repetible de la demo** solo en la cuenta designada. |
| `sync_service_test` | Funcionamiento sin conexión con la cola tras un reinicio, deduplicación, dos dispositivos con la escritura más reciente ganando, borrados sin resurrección, registros diarios, perfil y dos cuentas en el mismo dispositivo. |
| `week_scenario_test` | Escenario de la semana 2–8 nov 2026 (lógica, sin interfaz): **prioridad, urgencia, sin solapes con eventos, duración frente a tiempo disponible, cambios de energía, satisfacción, tareas sin duración, tareas sin hora, reprogramación repetida, agenda saturada, vencidas, completadas que no reaparecen, persistencia local sin red y agenda por día**. Verifica restricciones y propiedades, no recomendaciones exactas; también el determinismo. |
| `reschedule_regression_test` | Regresión del congelamiento: reprograma **tres veces seguidas** la misma tarea recomendada desde la interfaz, sin excepciones, sin duplicados y con cambio real de horario. |
| `notification_service_test` | Programación a la hora de inicio, sin duplicados, cancelación al completar, editar o borrar, aviso de atrasos como máximo una vez al día, historial limitado y reinicio de la app. |
| `month_scenario_test` | Escenario de un mes: las 10 validaciones y el informe `test/scenarios/month_report.md`. |
| `heavy_agenda_test` | Interfaz con unas 80 tareas sin errores. |
| `widget_test` | Primer arranque (bienvenida → invitado → cuestionario completo → registro del día, que no se repite el mismo día y vuelve al día siguiente); resumen; sincronía del header; energía; tarea rápida; planificación (disponibilidad → duración → alternativas → guardado); cancelar; completar y deshacer; posponer con replanificación; eliminar; tema claro por defecto y oscuro desde *Perfil*; campana de notificaciones; perfil; **evento incompleto que no se guarda**; flexibilidad por defecto (tarea reprogramable, evento fijo); duración manual y satisfacción sin perder el texto; panel de detalles editable con campos vacíos en gris; **calendario semana → mes → día** (caso 14 de la validación); **pendientes**; pantalla ancha; teléfono pequeño con texto al 130 %. |
| `test/firestore_rules/rules.test.mjs` | Dueño sí; otro usuario y sin sesión no; validación de forma y sello del servidor; **eventos sin fecha u hora rechazados**; **registros diarios** (id de fecha y energía de 0 a 100); **aislamiento entre dos cuentas de prueba**. |

### Resultados de la última verificación (29-oct-2026)

- `flutter analyze`: **sin incidencias**.
- `flutter test`: **168 de 168 aprobadas** (paso 10).
- `flutter build apk --debug`: **correcto** (Android SDK 36, Gradle 9.7.1, ~7 min): `build/app/outputs/flutter-apk/app-debug.apk`. Aviso no bloqueante: `firebase_auth` y `firebase_core` aplican el Kotlin Gradle Plugin, que versiones futuras de Flutter dejarán de admitir. No se instaló en un dispositivo.
- Reglas de Firestore en el emulador (`firebase-tools` 13, Java 26): **9 de 9 aprobadas**.
- `flutter build web --release`: **correcto**. En el navegador, Firebase se inicializa con el proyecto real `moodydo-783ef` (verificado en la consola de Edge: *Initializing Firebase firebase_core / firestore / auth*).
- **Cuenta de prueba `usuario@example.com`:** ya existe en Firebase Authentication con una contraseña **distinta** de la indicada; el script no la modificó (ver [Cuenta de prueba y escenario de la semana](#cuenta-de-prueba-y-escenario-de-la-semana)).
- **No verificado todavía con el proyecto real:**
  - leer/escribir en Firestore con la cuenta de prueba (depende de lo anterior);
  - publicar las reglas, porque requiere autorización;
  - notificaciones en un dispositivo Android real.
- Revisión visual: capturas en Edge headless a 390×844 comparadas con el mockup. No se ha probado en un teléfono físico.

## Arquitectura

```
lib/
  models/      Task, UserProfile, EnergyState, DailyLog
  algorithm/   energía, generador de espacios, scorer, motor de recomendaciones,
               replanificador, aprendizaje, racha/logros, saludos
  services/    repositorios de tareas, perfil, ajustes y registros diarios;
               almacenamiento con ámbito (ScopedStorage); háptica
  sync/        RemoteStore, FirestoreRemoteStore, IdentityService (correo),
               SyncService, GuestMigration, arranque de Firebase
  state/       SessionController (bienvenida/invitado/cuenta), AppController
               (casos de uso por ámbito), DevicePreferences (tema, vibración)
  screens/     SessionGate, Welcome, Onboarding, Shell, Home, Calendario,
               Racha, Perfil, flujos
  widgets/     esfera, fondo, header, navegación, tarjetas, panel de
               planificación, registro diario, hojas
  motion/      MotionScope, shaders, reloj ambiental, vuelo de tareas
  demo/        escenario de un mes, modo demostración, carga de la demo
shaders/       orb.frag, ambient.frag
firestore.rules, firebase.json, .firebaserc, firestore.indexes.json
```

- **Capas.** Las pantallas solo usan `AppController`, `SessionController` y `DevicePreferences`. Ningún widget consulta Firestore.
- **Ámbitos de datos.** `SessionController` crea un `AppController` por ámbito: `guest` o `user/<uid>`. Cada ámbito tiene repositorios propios sobre un prefijo de almacenamiento, de modo que los datos nunca se mezclan entre invitado y cuentas, ni entre cuentas distintas en el mismo dispositivo.
- **Local-first.** El almacenamiento del dispositivo es la fuente de verdad. Firestore es una réplica que solo existe para cuentas autenticadas.

## Tareas y eventos

| | Tarea | Evento |
| --- | --- | --- |
| Fecha y hora | Opcionales: puede quedar en *Pendientes* sin programar. | **Obligatorias**: se validan en el modelo (`Task.validate`), la interfaz, el controlador y las reglas de Firestore. |
| Duración | Opcional; `null` significa "desconocida" y se muestra en gris como "Sin duración". | Por defecto 60 min, visible y editable al crearlo. |
| Flexibilidad | **Reprogramable** por defecto (interruptor al crearla o editarla). | **Fija** por defecto; se puede marcar como reprogramable. |
| Fecha límite | Opcional y **distinta** del horario programado. El intérprete ya no confunde "antes del viernes" con programar el viernes. | No aplica. |
| Al planificar | Sin duración, el panel **pide una estimación** antes de buscar horarios; ofrece como sugerencia explícita la duración de concentración del cuestionario. Nunca se inventa una duración. | No se planifica: su hora es fija y se respeta como restricción. |
| Como restricción | Solo bloquea si tiene hora **y** duración conocidas. Una tarea "para el viernes" (solo fecha) o sin duración no bloquea. | Bloquea su horario. Los eventos antiguos sin duración bloquean de forma conservadora el resto del día. |

Los datos existentes no se migraron ni se convirtieron: los campos ya eran opcionales y solo cambiaron las validaciones y la interpretación.

**Edición de campos (paso 10).** Al escribir en la barra flotante aparece encima una tira de campos: categoría, fecha, hora (opcional), duración, prioridad, dificultad, satisfacción, flexibilidad y fecha límite. Cada uno se abre **sin cerrar el teclado ni perder el texto**. La duración se elige con una rueda (horas y minutos) o se escribe a mano; "Sin duración" es una opción explícita y nunca se inventa un valor. El panel de detalles reutiliza la misma tira y edita en el sitio.

**Satisfacción esperada.** Un solo control con cuatro etiquetas escribe dos variables del modelo:

| Etiqueta | `satisfaction` (puntaje, peso 0,12) | `mood` (costo energético) |
| --- | ---: | --- |
| Alegre | 5 | `happy` |
| Regular | 3 | `neutral` |
| Cansado | 2 | `tired` |
| Molesto | 1 | `stressed` |

## Cuestionario inicial y perfil heurístico

Lo responden la primera vez tanto las cuentas como los invitados. Son **6 preguntas**, cada una ligada a una variable del perfil:

| Pregunta | Variable del perfil | Uso en el algoritmo |
| --- | --- | --- |
| Días disponibles | `usualAvailability.weekdays` | Ventanas candidatas (generador). |
| Horario habitual | `usualAvailability` (inicio y fin) | Ventanas candidatas (generador). |
| Más / menos energía (mañana, tarde, noche) | `perceivedHigh/LowEnergyPeriods` | Subcomponente de energía percibida del puntaje. |
| Duración de concentración | `preferredFocusMinutes` | Duración sugerida cuando una tarea no la tiene. |
| Repartir o agrupar; pausa | `taskDistributionPreferences` | Subcomponentes de distribución y pausa del puntaje. |
| Bloques fijos (almuerzo, clases o trabajo) | `fixedRoutines` | Bloqueos que nunca se recomiendan. |

- Las respuestas se guardan también en `questionnaire`, para revisarlas en *Perfil*, donde se puede "Repetir cuestionario".
- Editar las respuestas **conserva el historial de aprendizaje**.
- No se preguntan "tipos de tareas que motivan": no tienen una variable ni una regla del algoritmo que las use.
- **Paso 10:** se quitó "¿Qué ocupa tu semana?" porque `UserProfile.context` no lo usa ninguna regla del algoritmo (el campo se conserva en el modelo para no romper datos guardados).
- **Nombre:** se pide al crear la cuenta, se edita en *Perfil* y se guarda en `profile.displayName`, así que se sincroniza con Firestore. El invitado también puede escribirlo (solo local).
- Al terminar hay una secuencia (la esfera "prepara" el perfil) ligada al **guardado real**. Si falla, se informa y se puede reintentar.

## Registro diario de energía y ánimo

- Al abrir la app por primera vez en un **día local** nuevo aparece un panel flotante con un deslizador de energía y un ánimo opcional. Se puede **omitir**.
- La clave del registro es la fecha local `yyyy-MM-dd`. Por eso hay **un registro por día**: volver al inicio o reiniciar la app no lo repite, y en la nube el id del documento es esa fecha.
- Se puede modificar tocando la métrica *Energía*.
- La energía fija el `EnergyState` del día, que alimenta la compatibilidad energética del puntaje.
- El **ánimo** se guarda en el historial, pero **no modifica el puntaje**: el anteproyecto excluye el análisis clínico y no hay una regla justificada para usarlo. No se hacen diagnósticos.
- El invitado lo guarda en local; una cuenta lo sincroniza en `users/{uid}/dailyLogs/{fecha}`.

## Modo invitado, cuentas y migración

- **Bienvenida**: *Iniciar sesión*, *Crear cuenta* o *Continuar como invitado*.
- **Invitado**:
  - No tiene sesión de Firebase y **no escribe en Firestore**: no existe `SyncService` en su ámbito, y lo verifica `session_test`.
  - Funciona sin conexión.
  - El inicio muestra un indicador discreto "Local", y *Perfil* explica el estado y permite crear una cuenta o iniciar sesión.
- **Cuenta** (Firebase Authentication, correo y contraseña):
  - Registro, inicio y cierre de sesión, y **recuperación de contraseña** (`sendPasswordResetEmail`).
  - Las contraseñas solo pasan por Firebase Auth: nunca se guardan en Firestore, en el dispositivo ni en el código.
  - Al cerrar sesión, los datos de la cuenta quedan en su ámbito local y vuelven al iniciar sesión.
- **Migración del invitado** (`GuestMigration`): al entrar a una cuenta, si hay datos de invitado sin migrar, se pregunta.
  - Las tareas **conservan su id**, así que repetir la migración no duplica nada. Si una tarea existe en ambos lados, gana la versión más reciente.
  - Los registros diarios se combinan por día.
  - Si la cuenta ya tiene un perfil, el usuario **elige** cuál conservar. El historial de aprendizaje más extenso no se pierde.
  - Todo se sube con la cola de sincronización y se **verifica** (`flush`).
  - **Solo si la subida quedó verificada** se ofrece borrar la copia de invitado, con confirmación. Si no, la copia se conserva.
  - Los datos de un invitado no pueden mezclarse con otra cuenta porque cada ámbito es independiente. La lista `guest_migrated_to` registra a qué cuentas ya se migraron.

## Notificaciones locales

`flutter_local_notifications` 22.3 + `timezone`, implementado en `lib/services/notification_service.dart` y conectado a `AppController`.

- **Qué se notifica:** el inicio de cada tarea o evento pendiente con fecha y hora; se programa a la **hora de inicio exacta** (instante absoluto, sin depender de la zona del plugin).
- **Atrasos:** si hay tareas vencidas, un único aviso "Tienes N tareas atrasadas" **como máximo una vez por día local**.
- **Sin duplicados:** cada tarea tiene un id de notificación estable (hash de su id). Al editarla se cancela y se reprograma; al completarla o borrarla se cancela. Las completadas nunca se notifican.
- **Reconciliación:** cada cambio de la agenda llama a `reconcile(tareas)` (coalescido y serializado). Al abrir la app se cancelan las programaciones antiguas y se vuelven a crear desde los datos, así que no quedan avisos huérfanos.
- **Sin conexión:** todo es local al dispositivo; no usa Firebase Cloud Messaging.
- **Historial interno:** la campana del encabezado abre la lista (programada, enviada, cancelada, aviso de atrasos), guardada por ámbito y limitada a 100 entradas.
- **Plataformas:** solo Android. En web y escritorio el panel indica que no están disponibles y no se programa nada.
- **Al cerrar sesión** se cancelan todas las notificaciones de esa cuenta.

Configuración Android (ya incluida):

- `AndroidManifest.xml`: permisos `POST_NOTIFICATIONS` (Android 13+) y `RECEIVE_BOOT_COMPLETED`, y los receptores `ScheduledNotificationReceiver` y `ScheduledNotificationBootReceiver` (reprograman tras reiniciar el teléfono o actualizar la app).
- `build.gradle.kts`: `coreLibraryDesugaring` (`desugar_jdk_libs` 2.1.4), requerido por el plugin.
- Se usa `AndroidScheduleMode.inexactAllowWhileIdle`: **no** requiere el permiso de alarmas exactas, pero Android puede retrasar el aviso unos minutos en reposo. Para exactitud al minuto habría que añadir `SCHEDULE_EXACT_ALARM` y pedirlo en ajustes (no se hizo por las restricciones de Google Play).
- El permiso de notificaciones se pide la primera vez que se abre la app en Android 13+. Si se deniega, la app sigue funcionando y el historial interno se mantiene, pero Android no muestra los avisos (el panel todavía no detecta ese caso; se reactiva desde los ajustes del sistema).

**No verificado en un dispositivo:** la entrega real de las notificaciones. La lógica (cuándo, cuáles, sin duplicados, cancelaciones, frecuencia de atrasos) está cubierta por `notification_service_test` con un programador simulado.

## Persistencia local y remota

### Local (`SharedPreferencesAsync`, con prefijo de ámbito `guest/` o `user/<uid>/`)

| Clave | Contenido |
| --- | --- |
| `moodydo.tasks.v1` / `.tombstones.v1` | Tareas (JSON compatible con versiones anteriores) y lápidas de borrado. |
| `moodydo.user_profile.v1` / `.updated_at.v1` | Perfil (incluidas las respuestas del cuestionario) y fecha de modificación. |
| `moodydo.daily_logs.v1` | Registros diarios. |
| `moodydo.settings.v1` | Nombre visible y último estado de energía. |
| `moodydo.sync.*` | Cola de cambios y cursores (solo cuentas). |
| Sin prefijo: `moodydo.device.v1`, `moodydo.session.v1` | Tema y vibración del dispositivo; último modo de sesión. |

Los datos guardados antes de existir los ámbitos se **copian** una sola vez al ámbito del invitado (`LegacyDataMigration`) y no se borran.

### Remota (Cloud Firestore, proyecto `moodydo-783ef`, base `(default)` en `nam5`)

```
users/{uid}                        { profile, profileUpdatedAtMs, schemaVersion, syncedAt }
users/{uid}/tasks/{taskId}         { ...Task, updatedAtMs, deletedAtMs|null, syncedAt }
users/{uid}/dailyLogs/{yyyy-MM-dd} { dateKey, energy, mood, skipped, updatedAt, updatedAtMs, syncedAt }
```

- **Sincronización** (`SyncService`, una instancia por cuenta):
  - Cola persistente y deduplicada.
  - Subidas transaccionales que **no sobrescriben versiones remotas más nuevas**.
  - Descargas incrementales con el cursor `syncedAt`, que es la hora del servidor.
  - Fusión: la escritura más reciente gana (LWW).
  - Reintentos con espera exponencial.
  - Estados visibles en el inicio y en *Perfil*: Sincronizado, Sincronizando, Pendiente (n), Error.
- La racha y los logros se derivan de las tareas y no se duplican en la base.

### Reglas de seguridad (`firestore.rules`)

- Solo el dueño (`request.auth.uid == uid`) lee y escribe su árbol. No hay acceso público ni entre usuarios, y sin sesión todo se rechaza (el invitado nunca escribe).
- Se validan los campos permitidos y sus tipos, el título (500 caracteres como máximo) y el sello del servidor; también que un **evento vigente tenga fecha y hora**, y el id de fecha y la energía de 0 a 100 en los registros diarios.
- Verificación: `test/firestore_rules` (9 de 9 en el emulador), incluido el **aislamiento entre dos cuentas de prueba**.
- **Publicación en el proyecto real:** pendiente de autorización: `firebase deploy --only firestore:rules`.

## Configuración de Firebase y plataformas

| Elemento | Estado |
| --- | --- |
| Proyecto `moodydo-783ef` (Firestore `(default)`, `nam5`) | Existe (verificado con `firebase projects:list` y `firestore:databases:get`). |
| Auth por correo y contraseña | Habilitado en la consola, según el usuario. |
| `flutterfire configure` | **Ejecutado**: apps Android (`com.example.moodydo`) y Web registradas (`firebase apps:list`); `lib/firebase_options.dart` y `android/app/google-services.json` generados; plugin `com.google.gms.google-services` añadido en Gradle. |
| `.firebaserc` | `default: moodydo-783ef`. |
| Inicialización | `initFirebase()`. Si falla, la app sigue solo en modo invitado. En web release se inicializa correctamente. |
| Reglas | Probadas en el emulador; **falta publicarlas**. |
| iOS / escritorio | No configurados (fuera de alcance). |

`firebase_options.dart` y `google-services.json` contienen configuración **pública** del cliente (no son secretos) y se versionan. **No** se incluye ninguna credencial administrativa ni clave de cuenta de servicio.

## Cuentas de prueba y datos de demostración

**Crear las dos cuentas de prueba** (no se inventan correos ni contraseñas):

1. Ve a Firebase Console → *Authentication* → *Users* → **Add user**, dos veces, con correos que controles.
2. Para las pruebas de inicio de sesión, guarda las credenciales en `test/.test_accounts.json` (ignorado por git), con el formato `{"a": {"email": "...", "password": "..."}, "b": {...}, "demo": "a"}`.

**Cargar la demo** en la cuenta designada:

1. Ejecuta la app con `--dart-define=MOODYDO_DEMO_ACCOUNT=<correo-de-la-cuenta-demo>`.
2. Inicia sesión con esa cuenta.
3. Ve a *Perfil* → **Cargar datos de demostración** → confirma.
4. El resultado informa cuántas tareas y registros se cargaron y cuántos se omitieron.

Garantías de la carga (`DemoSeeder`):

- Genera el escenario sintético de un mes (el mismo de las pruebas) con ids estables `demo-<n>`. **Repetir la carga no duplica**: reemplaza los mismos documentos.
- No toca otros documentos, conserva el perfil si la cuenta ya tenía uno y omite los días que ya tienen registro.
- Solo aparece y funciona en la cuenta designada. Nunca se carga automáticamente en cuentas nuevas.
- Usa la sesión del propio usuario y las reglas normales, sin credenciales privilegiadas.
- Lo verifica `session_test` con un Firestore simulado.

### Cuenta de prueba y escenario de la semana

Escenario reproducible `lib/demo/week_scenario.dart`: estudiante universitario que también trabaja, **lunes 2 a domingo 8 de noviembre de 2026**.

| Contenido | Detalle |
| --- | --- |
| Perfil | Nombre "Usuario de prueba"; disponible L–V 7–22, sáb 8–20, dom 9–18; almuerzo 12–13 (rutina fija); más energía en la mañana, menos en la tarde; bloques de 50 min con pausas de 10. |
| Eventos fijos | Cálculo (lun/mié 8–10), Programación (mar/jue 10–12), trabajo (mar/jue 14–18), reunión de proyecto (mié 16), tutoría (vie 9). Gimnasio (lun/mié/vie 18) es un evento **reprogramable**. |
| Tareas | Prioridad **crítica** (importancia 3 + límite el miércoles), alta, media y baja; límites distintos; duraciones de 20 a 180 min; una **sin duración**; una **sin hora** (solo fecha); una **fija** con hora; una **flexible** programada; una **vencida sin completar**; una **completada**. |
| Energía por día | 80, 55, 40, 70, 35, 85 y 60 %, con ánimo en algunos días. |

El modelo tiene tres niveles de prioridad (`importance` 1–3); "crítica" se representa como importancia 3 con fecha límite inminente. Todos los ids empiezan por `week2026-`.

**Carga en Firebase (solo `moodydo-783ef`):**

```powershell
dart run tool/export_week_scenario.dart          # escribe build/seed/week_scenario.json (no versionado)
cd test/firestore_rules; npm install; cd ../..   # instala el SDK web de Firebase
$env:MOODYDO_TEST_EMAIL = "usuario@example.com"
$env:MOODYDO_TEST_PASSWORD = "<contraseña de prueba>"
node tool/seed_test_account.mjs
Remove-Item Env:MOODYDO_TEST_PASSWORD
```

- Las credenciales **solo** se leen de variables de entorno: no se guardan en archivos, en el repositorio ni en Firestore.
- Usa la configuración pública del cliente web y la sesión del propio usuario: las reglas normales se aplican y no hace falta ninguna credencial administrativa.
- Se niega a ejecutarse si `firebase_options.dart` apunta a otro proyecto.
- Inicia sesión; si la cuenta no existe la crea. Si el correo existe con otra contraseña, **se detiene sin modificar nada**.
- **Idempotente:** solo escribe documentos `week2026-*` (reemplaza los suyos si nadie los editó después de la carga, según `updatedAtMs`), el perfil solo si la cuenta no tiene uno y los registros diarios solo en días sin registro. Nunca borra ni toca otros documentos. Informa cuántos escribió y cuántos omitió.

**Resultado al ejecutarlo (29-oct-2026):** `usuario@example.com` **ya existía** en Authentication con una contraseña distinta de la indicada (`signIn` → `auth/invalid-credential`, `create` → `auth/email-already-in-use`). El script se detuvo y **no se cargó nada**. Para completarlo, el dueño del proyecto debe elegir una opción en Firebase Console → *Authentication* → *Users*:

1. Si esa cuenta es solo de prueba: eliminarla (menú ⋮ → *Delete account*) y volver a ejecutar el script, que la creará con la contraseña de las variables de entorno. Sus datos antiguos en `users/<uid-anterior>` quedarían huérfanos; se pueden borrar desde *Firestore*.
2. Si se quiere conservar: ejecutar el script con la contraseña real de la cuenta. *Reset password* no sirve aquí porque `example.com` no recibe correo.

La carga escribe con `syncedAt` del servidor, así que las **reglas deben estar publicadas** (`firebase deploy --only firestore:rules --project moodydo-783ef`) o la base debe permitir la escritura del dueño; si la escritura se rechaza, el script muestra el código de error.

## Algoritmo heurístico

1. **Espacios disponibles** (`AvailableSlotGenerator`): disponibilidad semanal, menos rutinas, eventos y tareas con hora y duración; se recorta a `now`, a la fecha límite y al horizonte de 14 días, y se filtra por duración.
2. **Puntaje** (`SlotScorer`, de 0 a 100):

   | Componente | Peso | Variable |
   | --- | ---: | --- |
   | Prioridad | 0,25 | `importance` (1–3) |
   | Compatibilidad energética | 0,20 | energía del día proyectada frente al costo (`complexity`, `mood` de la tarea) |
   | Urgencia | 0,18 | cercanía de `deadline` (7 días) |
   | Hora deseada | 0,15 | distancia a la hora pedida por el usuario |
   | Satisfacción esperada | 0,12 | `satisfaction` (1–5) |
   | Preferencias | 0,10 | horas preferidas o evitadas, distribución y pausa, energía percibida e **historial aprendido** |

   Las variables se mantienen separadas: la prioridad no es complejidad; la complejidad (de la tarea) no es la energía (del usuario); la satisfacción esperada no es la real; la fecha límite no es el horario programado.
3. **Selección** (`ScheduleRecommendationEngine`):
   - La mejor opción.
   - Alternativas separadas al menos 1 h, priorizando **otra franja (mañana, tarde, noche) u otro día**.
   - La hora del usuario: válida, ajustada al inicio libre más cercano o imposible (visible y no seleccionable). Si coincide con la mejor, se fusiona sin duplicarse.
4. **Retroalimentación** (`ProfileLearning`): muestras desde la primera observación. A partir de 3 muestras cada actualización se limita a ±0,05 y el total a ±0,20; el feedback es idempotente y el efecto sobre el puntaje es de ≤ 10 puntos.
5. **Replanificación** (`AgendaReplanner`): se valida con el generador, así que no crea conflictos. Nada se aplica sin confirmación, y las tareas fijas solo se mueven con autorización.

## Sistema visual y animaciones

La referencia principal es `MockupMoodyDo.jpeg`.

**Ajustes del paso 9 respecto de `MoodyDoActual.jpeg`:**

- **Paleta** más cercana al negro azul noche (`#050C18`).
- **Fondo** con viñeta y luz concentrada detrás de la esfera.
- **Densidad:**
  - inicio más compacto (header de 56, esfera de 118, métricas, "En este momento" y filas más bajas);
  - filas de tareas en una línea;
  - la fecha límite solo aparece si difiere del día programado;
  - el ✨ de recomendado va junto al título.
- **Navegación** más baja.
- **Contadores** animados en las métricas.

**Animaciones** (todas respetan "reducir movimiento", se cancelan al salir y reflejan estados reales):

| Momento | Animación |
| --- | --- |
| Apertura | Bienvenida con la esfera que crece y elementos escalonados; transición entre la sesión y la app. |
| Entrada al inicio | Secciones escalonadas (una vez). |
| Cuestionario | Transiciones laterales, barra de progreso y pulso de la esfera por respuesta; secuencia final ligada al guardado. |
| Energía diaria | La esfera cambia de color y brillo con el deslizador. |
| Planificación | La esfera entra en estado "planificando" (giro rápido, ondas expansivas y partículas). |
| Alternativas | Aparecen escalonadas. La elegida se resalta y muestra un indicador de guardado. |
| Programación | **Vuelo** de la tarea hacia el icono de Calendario (fecha futura), *Tareas de hoy* (hoy) o *Sin fecha* (sin programar). Ocurre **solo tras guardar con éxito**; si falla, el error queda en el panel con "Reintentar" y se conserva la selección. |
| Estadísticas | Contadores y progreso animados; destello de la esfera al completar. |
| Navegación | `PageView` con el header sincronizado. |
| Sincronización | Cambio animado del indicador (Local, Sincronizando, Sincronizado, Pendiente, Error). |

**Técnica:** la esfera (`orb.frag`) y el fondo (`ambient.frag`) son shaders de fragmentos de un solo pase con uniformes de estado: energía, progreso, pulso y "planificando". El fondo se repinta a ~30 fps y se pausa con `TickerMode` y en segundo plano. Hay pintores de respaldo si un shader no carga.

**Háptica:** solo en Android e iOS; se puede desactivar en *Perfil*.

**Ajustes del paso 10:**

- **Tema claro por defecto**: fondo blanco con luces difusas azul y verde muy suaves (el mismo `ambient.frag`, sin viñeta en claro). El oscuro se elige en *Perfil* (Sistema, Claro u Oscuro).
- **Sin sombras negras ni paneles 3D**: las superficies usan un borde fino; solo la pastilla central de la navegación conserva su brillo de marca.
- **Encabezado**: la campana de notificaciones sustituye al interruptor de tema.
- **Barra de creación flotante y translúcida**, superpuesta al contenido; la lista deja espacio inferior para no quedar oculta.
- **Filas de tareas**: el control de completar pasa a la derecha.
- **Calendario**: el título del mes despliega una **vista mensual**; las flechas avanzan por semana o por mes según la vista, y al elegir un día se vuelve a la semana.
- **Detalles**: panel compacto y centrado, editable en el sitio; los campos opcionales vacíos se muestran en gris.

## Requisitos del anteproyecto y estado de cumplimiento

Fuente: `Algoritmo_de_Planificación.pdf`. La columna *Origen* distingue:

- **A**: requisito del anteproyecto.
- **D**: decisión tomada durante el desarrollo.
- **P**: propuesta nueva del paso 9.

| Requisito | Origen | Estado | Evidencia | Acción / justificación |
| --- | --- | --- | --- | --- |
| Algoritmo que pondere prioridad, duración, energía, disponibilidad y satisfacción | A (alcance, obj. 2) | Implementado | `slot_scorer.dart`, `slot_scorer_test`, `month_scenario_test` | — |
| Variables de energía, ánimo y satisfacción esperada al ingresar | A (§4.1) | Implementado | Detalles de la tarea, registro diario, `task.dart` | El ánimo de la tarea modifica el costo energético; el ánimo diario solo se registra (sin regla justificada). |
| Hasta tres alternativas de agendamiento | A (§4.1) | Implementado | `schedule_recommendation_engine.dart`, panel, pruebas | — |
| Reprogramación ante imprevistos | A (§4.1, fase 2.4) | Implementado | `agenda_replanner.dart`, `agenda_replanner_test` | Siempre con confirmación (decisión de diseño). |
| Retroalimentación que ajuste recomendaciones | A (§3.1.1) | Implementado | `profile_learning.dart`, `profile_learning_test` | Heurístico y acotado, sin ML entrenado (el anteproyecto inicia con un modelo heurístico, §5.4). |
| Entrada en lenguaje natural (NLP) | A (§4.2.3) | Parcial | `input_interpreter_service.dart` y su prueba | Reglas en español para fechas, horas, tipo y "antes de"; no es un modelo de lenguaje. Se propone mantenerlo así por alcance. |
| CRUD de tareas y eventos | A (fase 3.3) | Implementado | Hojas de detalle y edición, `widget_test` | Eventos con fecha y hora obligatorias (P). |
| Vistas de calendario y perfil | A (fase 3.4) | Implementado | `calendar_screen.dart`, `profile_screen.dart` | Se añadió la vista de pendientes (P). |
| Base de datos local | A (fase 3.2: Room/SQLite) | Implementado (otra tecnología) | Repositorios con `SharedPreferences` | D: el volumen de datos personales es pequeño y JSON por ámbito basta; migrar a SQLite no aporta al objetivo. |
| Reporte de métricas | A (§4.1) | Parcial | Pantalla Racha (racha, completadas, duración estimada vs. real), informe del escenario | Falta exportar métricas para el informe de validación con usuarios. |
| Interfaz minimalista de dos secciones (planificación y reportes) | A (§4.2.3) | Implementado con ajustes | Inicio y Calendario (planificación) y Racha (reportes) | D: la sección Calendario se separó del inicio por usabilidad. |
| Prototipo Android (APK) | A (obj. 3) | Compila (debug) | `flutter build apk --debug` correcto el 29-oct-2026 | Falta probarlo en un dispositivo y firmar el release. |
| Validación con usuarios reales (SUS, cumplimiento, satisfacción, adaptabilidad) | A (obj. 4, fase 4) | Pendiente | Solo hay métricas sintéticas | Etapa de validación del trabajo de grado; no se puede simular. |
| Evaluación comparativa frente a planificación manual | A (§4.1) | Pendiente | — | Diseñar el protocolo en la fase 4. |
| SRS, diseño (UML, base de datos) e informe | A (§4.3) | Fuera del código | — | Documentos académicos; este README sirve de insumo. |
| Sin iOS/Web ni sincronización multiplataforma | A (§4.1 limitaciones) | **Desviación consciente** | Web solo para desarrollo; Firebase | P/D: el usuario pidió cuentas y nube. Se documenta como ampliación: web no es entregable y el invitado conserva un uso solo local. |
| Sin integraciones externas, colaboración ni análisis clínico | A | Respetado | — | El ánimo no se usa para diagnosticar. |
| Cuestionario inicial, registro diario, invitado/cuenta, migración, demo en la nube | P | Implementado | `session_test`, `widget_test`, reglas | Refuerzan el perfil heurístico y la validación. |

**Fuera de alcance, con justificación:**

- Inicio con Google o Apple: requiere SHA-1 y configuración adicional, y no aporta al objetivo.
- SQLite/Room: ver arriba.
- Modelo de lenguaje real para la entrada.
- Análisis o uso del ánimo diario en el puntaje: no tiene una regla justificable y el anteproyecto excluye el análisis clínico.
- iOS y escritorio.
- Exportación avanzada de reportes: se propone una versión acotada (CSV de métricas) si la fase de validación la requiere.

## Escenario de validación de un mes

`lib/demo/month_scenario.dart` es determinista (semilla 2026, reloj controlado) y usa los casos de uso reales: registro diario, recomendaciones, intentos, replanificación y conflictos, incluidos días sin espacios viables. Las 10 validaciones están en `test/month_scenario_test.dart`.

**Métricas sintéticas** (no describen el uso de personas reales):

| Métrica | Valor |
| --- | ---: |
| Tareas creadas / agendadas con recomendación | 60 / 57 |
| Sin espacio viable | 3 |
| Intentos: completadas · pospuestas · interrumpidas | 56 · 12 · 5 (76,7 % completadas) |
| Error absoluto medio de duración | 5,5 min |
| Satisfacción media | 3,98 / 5 |
| Replanificaciones propuestas / aplicadas | 26 / 24 |
| Tareas fijas movidas sin autorización | 0 |
| Propuestas del usuario evaluadas / respetadas tal cual | 19 / 8 |

## Limitaciones conocidas y pendientes para la entrega

- **Firebase real sin verificar:**
  - la cuenta `usuario@example.com` existe con otra contraseña (ver arriba), así que no se cargó el escenario;
  - falta publicar las reglas (requiere autorización);
  - falta probar la sincronización entre dos dispositivos reales.
- **Android:** el APK de depuración compila, pero no se ha instalado en un teléfono; el de release no se compiló (requiere firma). El wrapper de Gradle es 9.7.1 con AGP 9.0.1, más el plugin de Google Services.
- **Notificaciones:** sin probar en un dispositivo; la programación es inexacta (puede retrasarse unos minutos en reposo).
- **Sin prueba en teléfono físico:** faltan la fluidez, la háptica y las safe areas reales.
- **Conflictos:** LWW por documento con el reloj del dispositivo para `updatedAtMs`; el perfil es un único documento.
- **Recuperación de contraseña:** el envío depende de la plantilla de correo de Firebase. Se verificó con un doble de prueba, no con un correo real.
- **Tipografía:** Outfit se descarga en tiempo de ejecución.
- **Algoritmo:** la escala de satisfacción es provisional (1–5); "alto esfuerzo" no está definido; no hay excepciones por fecha en la disponibilidad.
- **Validación con usuarios:** pendiente (fase 4 del anteproyecto).

## Decisiones técnicas

| Decisión | Justificación |
| --- | --- |
| Invitado sin Firebase (se reemplazó la identidad anónima del paso 8) | Requisito explícito: el invitado no envía datos a la nube y funciona sin conexión. |
| Datos por ámbito (`ScopedStorage`) | Aísla invitado y cuentas en el mismo dispositivo sin borrar nada al cambiar de sesión. |
| `AppController` sobre el `Navigator` (en `MaterialApp.builder`, con `GlobalKey` de navegador) | Diálogos y rutas ven el controlador de la sesión, y el `Navigator` sobrevive al cambio de ámbito. |
| Migración con ids estables y verificación antes de borrar | Evita duplicados y pérdida de datos. |
| Registro diario con la fecha local como id | Un solo registro por día y por dispositivo, también en la nube. |
| Tareas sin duración no se planifican sin preguntar | No se inventan duraciones; se pide una estimación con una sugerencia explícita. |
| Alternativas por franja u otro día | Evita tres horarios casi idénticos. |
| Vuelo de la tarea solo tras guardar | La animación nunca simula un guardado que falló. |
| Carga de la demo desde la app con la sesión del usuario | No requiere credenciales administrativas y respeta las reglas. |
| Paquetes de Firebase 5.1 / 7.x | Versiones compatibles entre sí. |

## Paso 10 — Registro de avance

### Congelamiento al reprogramar una tarea recomendada

- **Síntoma:** al pulsar "Buscar horario" en una tarea que ya tenía duración, el panel de planificación quedaba en blanco y la app dejaba de responder.
- **Causa:** `_RecommendationPanelState.initState` llamaba directamente a `_plan()` cuando la tarea ya tenía duración. `_plan` lee `MediaQuery` (reducir movimiento) y llama a `setState`, lo que en `initState` lanza *"dependOnInheritedWidgetOfExactType<MediaQuery>() was called before initState() completed"*. La excepción dejaba el panel sin construir y la animación de "planificando" sin terminar.
- **Corrección:** `_plan()` se ejecuta en un `addPostFrameCallback` (con comprobación de `mounted`). No se añadió ningún `try/catch` vacío.
- **Prueba:** `test/reschedule_regression_test.dart` reprograma la misma tarea tres veces seguidas desde la interfaz.

### Implementado

- Interfaz: tema claro, campana de notificaciones, barra flotante, edición de campos en línea, rueda de duración con entrada manual, satisfacción con etiquetas, flexibilidad, panel de detalles editable y vista mensual (ver [Sistema visual](#sistema-visual-y-animaciones)).
- Nombre pedido al registrarse, editable y sincronizado.
- Cuestionario de 6 preguntas.
- Notificaciones locales con historial (ver [Notificaciones locales](#notificaciones-locales)).
- Escenario de la semana, script de carga idempotente y 16 pruebas de validación del algoritmo.

### Simplificaciones

- Se eliminaron `input_details.dart` e `input_preview.dart` y la hoja de edición separada: la barra de creación y el panel de detalles comparten `task_fields.dart`.
- Se quitó el interruptor de tema del encabezado (el tema vive en *Perfil*).
- Se quitó la pregunta de contexto del cuestionario.

## Paso 9 — Registro de avance

### Diagnóstico inicial (29-oct-2026)

- **Firebase:** el proyecto `moodydo-783ef` y Firestore existían, pero no había apps registradas, `.firebaserc` ni `firebase_options.dart` real (FlutterFire CLI no estaba instalado). Se indicó el comando y el usuario lo ejecutó; se verificó el resultado (apps Android y Web, archivos generados y plugin de Gradle).
- **Mockup frente a captura actual:** la versión anterior era más azul y menos densa (0 tareas visibles frente a 4 en el mockup).
- **Anteproyecto:**
  - Exige un prototipo Android, las variables del algoritmo, 3 alternativas, reprogramación, métricas y validación con usuarios.
  - Excluye web y la sincronización multiplataforma, por lo que Firebase se documenta como desviación consciente.

### Implementado

- Sesiones invitado/cuenta con ámbitos de datos, autenticación por correo, recuperación de contraseña y migración verificada.
- Cuestionario inicial (7 preguntas mapeadas al perfil) y registro diario de energía y ánimo (uno por día local).
- Tareas frente a eventos en el modelo, la interfaz, el generador, el intérprete y las reglas. Se corrigió que "antes de X" se interpretara además como horario programado.
- Panel flotante de planificación, alternativas diversas y vuelo de la tarea al destino real tras guardar.
- Vista de pendientes (vencidas, sin programar, programadas) e indicador de sincronización.
- Reglas con `dailyLogs` y validación de eventos (9 de 9 en el emulador). Carga repetible de la demo.
- Ajuste visual hacia el mockup y animaciones de los momentos clave.

### Incidencias resueltas

- **`AppController` bajo `MaterialApp`:** los diálogos y las rutas no lo veían. Se movió a `MaterialApp.builder`, con una `GlobalKey` de navegador.
- **Firebase en web release:** fallaba por un registro de plugins obsoleto en la caché de compilación. Se resolvió limpiando `.dart_tool/flutter_build`; se verificó que en perfil sí inicializaba.
- **Fuentes anchas en las pruebas:** revelaron desbordamientos en el cuestionario y en las filas de pendientes, y se corrigieron.

## Paso 8 — Registro de avance

### Fase A · Auditoría (22-oct-2026)

- Línea base: `flutter analyze` sin incidencias; `flutter test` con 80 pruebas aprobadas y 3 fallidas en `test/widget_test.dart`. Las fallidas esperaban textos o pasos de la interfaz anterior.
- **El README estaba desactualizado.** Las piezas 6 y 7 sí existían en el código y estaban conectadas a la interfaz:
  - La pieza 6 funcionaba de punta a punta.
  - La pieza 7 estaba conectada, pero no producía efectos.
- Fallos encontrados en la pieza 7:
  - `AgendaReplanner` usaba `copyWith(x: null)`, que no borra el horario. Por eso nunca encontraba espacios.
  - Además, movía las tareas que se solapaban en lugar de la tarea pospuesta.
  - `ProfileLearning` exigía 3 muestras previas para guardar la primera, así que nunca aprendía. Tenía también un error de precedencia en `?? 0 +` y límites sin implementar.
  - El historial aprendido no se usaba en ninguna puntuación.
- Fallos encontrados en la interfaz:
  - Toda la lógica de negocio vivía en `HomeScreen`.
  - El header parpadeaba al saltar entre las páginas 0 y 2: `onPageChanged` recibía la página intermedia.
  - La racha estaba fija en 7 y el nombre de usuario estaba escrito en el código.
  - Los paquetes `glassmorphism`, `flutter_animate` y `provider` estaban declarados pero no se usaban.
  - No había háptica y el fondo era estático.
- No había Firebase ni archivos de configuración remota.

### Fase B · Estabilización funcional

- **Generador:** toda tarea agendada bloquea su franja, sea fija o reprogramable. Una recomendación nunca crea un solapamiento. Mover una tarea reprogramable requiere una replanificación confirmada.
- **Motor de recomendaciones:**
  - La propuesta del usuario se valida contra las ventanas libres, que ya descuentan el pasado, el deadline, las rutinas y la agenda.
  - La propuesta imposible conserva su lugar y queda marcada con `isSelectable == false`.
  - El ajuste busca el inicio libre más cercano.
- **Replanificador** (reescrito):
  - `ReplanningTrigger.postponed` e `interrupted` mueven la tarea afectada a un horario posterior.
  - `conflict` mueve solo las tareas reprogramables que colisionan.
  - Una tarea fija solo aparece en una propuesta si es la tarea pospuesta. En ese caso se marca `isFixed` para pedir autorización explícita.
  - La agenda resultante se valida con el generador.
- **Aprendizaje:**
  - Se registran muestras desde la primera observación y el umbral de 3 decide cuándo una franja cuenta como "aprendida".
  - Cada actualización está limitada a ±0,05 y el desvío acumulado a ±0,20.
  - Se guarda un ajuste acumulado por objetivo y el feedback es idempotente (`feedbackKey`).
  - Posponer o interrumpir cuenta como intento no completado.
- **Scorer:** el componente de preferencias (10 %) ahora incluye la compatibilidad aprendida (categoría-hora y energía por franja) y los periodos de energía alta o baja declarados. Las explicaciones lo mencionan.
- **Modelo y repositorios:**
  - `Task` recibe `updatedAt` (lo asigna el repositorio y se necesita para sincronizar), getters de horario y nuevos flags de limpieza.
  - `EnergyState` ahora es serializable.
- **Nuevos componentes:**
  - `AppController` (estado y casos de uso fuera de los widgets).
  - `AppSettingsRepository` (tema, háptica, nombre y energía persistidos).
  - `StreakCalculator` (racha real y logros derivados).
- **Pruebas nuevas:** `agenda_replanner_test`, `profile_learning_test` y `app_controller_test`, además de casos nuevos en el motor y el generador. Resultado: 106 aprobadas. Siguen fallando las 3 pruebas de widgets previas, ligadas a la interfaz que se rediseña en la fase C.

### Fase C · Sistema visual y navegación

- Se definieron los tokens oscuro/claro (`MoodyColors`), las superficies de sombra plana y la tipografía del tema.
- Se creó el shell: header (tema, marca, perfil), navegación inferior Calendario · MoodyDo · Racha y navegación lateral en pantallas anchas.
- Se corrigió la causa real del header que "reaccionaba al revés": `onPageChanged` recibía la página intermedia durante `animateToPage`. Hay prueba de regresión fotograma a fotograma.
- Inicio se rehízo según la referencia.
- Pantallas nuevas: Calendario, Racha y logros, y Perfil.
- Hojas nuevas: detalle y edición, recomendaciones comparables (rol, puntaje, factores, propuesta imposible no seleccionable), feedback breve y replanificación con antes/después.
- Se eliminaron `top_nav_menu`, `summary_cards_row`, `task_timeline_card` y la hoja de recomendaciones anterior.
- Las pruebas con fuentes anchas revelaron desbordamientos, que se corrigieron con `Wrap`, `FittedBox`, `OverflowBar` y un diseño adaptable de "En este momento".

### Fase D · Animaciones y háptica

- Se crearon `orb.frag` y `ambient.frag`, con `MotionScope`, `AmbientClock` (pausa con `TickerMode` y con el ciclo de vida, fondo a ~30 fps) y pintores de respaldo.
- La esfera reacciona a la energía, el progreso, las celebraciones y los toques.
- Se añadió `Haptics` con un interruptor en Perfil.
- Ajustes tras revisar las capturas: esfera más luminosa e iridiscente, fondo menos saturado y tipografía heredada del tema. Antes, `AppText` fijaba `'Outfit'`, que no coincidía con la familia registrada por `google_fonts`.

### Fase E · Firebase

- Repositorios local-first con listeners, lápidas y fusión LWW.
- `SyncService` con cola persistente, reintentos, cursor por sello del servidor y unión de cuentas.
- Firestore con transacciones; Auth anónimo con vinculación.
- Arranque tolerante a la falta de configuración.
- Reglas de seguridad probadas en el emulador.
- Corrección de paso: `TaskRepository.saveTasks` actualizaba la caché antes de escribir en disco.

### Fase F · Validación

- Escenario determinista de un mes, prueba con las 10 validaciones e informe sintético.
- Prueba de interfaz con agenda cargada y modo demostración en memoria.
- Hallazgos durante el escenario, todos de la simulación y no del algoritmo:
  - una comprobación revisaba tareas ya completadas;
  - los conflictos manuales no pasaban por la resolución que ofrece la app;
  - no había casos reales "sin espacio".

  Se corrigió el escenario y se documentaron los criterios.

### Fase G · Documentación

- README consolidado como informe de continuidad. Se conservan el registro original de las piezas 1–5 y el historial.

## Registro original de las piezas 1–5

> Registro escrito durante las piezas 1–5, antes del paso 8. Se conserva como historial; donde contradiga las secciones anteriores (por ejemplo, "pendiente", "no se persiste" o "solo bloquean las fijas"), prevalece el estado actual descrito arriba.

### Modelo de tarea

`Task` ya existía antes de trabajar la pieza 2. Se mantuvo una única entidad para evitar romper creación, edición, listado, eliminación, completitud, NLP y datos guardados.

| Campo | Significado y uso |
| --- | --- |
| `id` | Identificador opcional al construir un borrador; `TaskRepository.addTask` asigna uno al guardarlo. |
| `title`, `description` | Nombre y detalle de la tarea. El título puede ser producido por el intérprete a partir del texto de entrada. |
| `type` | `task` o `event`. El intérprete aplica una heurística para reconocer eventos. |
| `scheduledDate`, `scheduledHour`, `scheduledMinute` | Fecha y hora actualmente asignadas. No implican que exista generación automática de horarios. |
| `deadline` | Plazo límite; el modelo y el intérprete actual lo asocian a eventos. Se conserva separado del horario asignado. |
| `importance` | Prioridad actual de la interfaz: 1 baja, 2 media, 3 alta. No se cambió su escala. |
| `complexity` | Entero opcional de complejidad/demanda. No tiene escala formal documentada y aún no se convierte en energía. |
| `satisfaction` | Entero opcional para satisfacción esperada. El flujo actual no lo captura ni define su escala. |
| `mood` | Enum de ánimo asociado (`happy`, `neutral`, `fun`, `tired`, `stressed`); se selecciona y muestra en la interfaz. No equivale al feedback energético posterior. |
| `durationMinutes` | Duración estimada. No se agregó duración real; algunos componentes usan valores predeterminados solo para dibujar intervalos cuando falta este dato. |
| `category` | Categoría opcional en texto, por ejemplo Personal, Trabajo o Estudio. |
| `generatedByAlgorithm` | Booleano que distingue origen manual (`false`, predeterminado) de origen algorítmico (`true`). No se generan recomendaciones en esta etapa. |
| `aiReason` | Explicación legible asociada a una tarea generada; se conserva, pero no se crea automáticamente. |
| `isCompleted`, `completedAt`, `energyFeedback` | Resultado registrado después de completar. El usuario puede seleccionar Bien, Normal, Cansado o Mal y reabrir la tarea. |

`copyWith` mantiene la actualización inmutable y ofrece indicadores para limpiar la fecha de completitud y el feedback al reabrir. La representación JSON guarda el estado como `status` y la lectura también acepta el booleano histórico `isCompleted`; los enums se serializan por nombre y las fechas como ISO 8601.

#### Distinción de ánimo y satisfacción

El enum `mood` se usa directamente en la vista. La tarjeta actualmente presenta su valor con el rótulo “Satisfacción: …”, mientras que el campo numérico `satisfaction` es distinto y no se asigna en el flujo vigente. Esta inconsistencia de nomenclatura quedó documentada, pero no se cambió la interfaz ni se inventó una escala. Debe resolverse al acordar el significado funcional de ambos conceptos.

### Perfil del usuario

`UserProfile` está compuesto por datos proporcionados por la persona y por estructuras históricas reservadas para futuras actualizaciones heurísticas:

- `context`: enum independiente con estudiante, trabajador, ambos u otro; `otherContextDescription` permite describir el último caso.
- `usualAvailability`, `preferredTimeRanges` y `avoidedTimeRanges`: listas de `WeeklyTimeRange`, cada una con días de semana y límites en minutos desde medianoche.
- `perceivedHighEnergyPeriods` y `perceivedLowEnergyPeriods`: periodos percibidos por la persona, no una estimación calculada por el sistema.
- `fixedRoutines`: nombre y rango semanal de cada rutina fija.
- `taskDistributionPreferences`: preferencias opcionales como espaciar o agrupar tareas, alternar esfuerzo, pausa preferida y máximo de tareas exigentes consecutivas.
- `history`: contenedor de `HourlyEnergyPattern`, `TaskTimeCompatibility`, `TaskDurationHistory`, `CompletionBehaviorHistory` y `ProfileFeedbackAdjustment`. Son datos estructurados con muestras y fecha de actualización; no hay lógica que los calcule o modifique automáticamente todavía.

Los rangos se repiten semanalmente, no representan excepciones por fecha y no cruzan medianoche en un único objeto. Para cruzar ese límite se deben usar dos rangos. El modelo valida días y minutos, pero todavía no se usa para encontrar espacios ni puntuar opciones.

### Modelo de energía

La pieza 3 separa la variable dinámica del modelo de tarea:

- `EnergyState.currentEnergy` es el nivel actual entre 0 y 100. El constructor limita cualquier valor fuera del rango y `updatedAt` marca el momento de referencia.
- `EnergyCalculator` recibe el estado, el momento de actualización, una tarea completada opcional y una duración explícita de recuperación. No añade campos a `Task` ni modifica `UserProfile`.
- `EnergyUpdate` expone energía antes/después, id de tarea, desgaste por tiempo, costo estimado, recuperación y un costo observado opcional. Es un resultado en memoria; su persistencia y actualización histórica quedan pendientes.
- El dashboard sustituye el valor fijo anterior por “Indicar”. La tarjeta abre un slider de 0 a 100, en pasos de 5, y muestra el nivel informado. Si no se ha indicado energía, completar una tarea no ejecuta una actualización energética.

Las reglas iniciales están centralizadas en `EnergyRules` y se pueden configurar al crear `EnergyCalculator`:

| Regla | Valor inicial | Interpretación |
| --- | ---: | --- |
| `timeWearPerHour` | 2 puntos/hora | Desgaste lineal desde `updatedAt` hasta el momento de actualización. |
| `taskCostPerComplexityPoint` | 5 puntos por nivel | Complejidad positiva multiplicada por este valor. Complejidad ausente o no positiva cuesta 0. |
| `positiveMoodCostMultiplier` | 0.8 | `happy` y `fun` reducen un 20% el costo estimado. |
| `neutralMoodCostMultiplier` | 1.0 | `neutral` o mood ausente no cambia el costo base. |
| `negativeMoodCostMultiplier` | 1.25 | `tired` y `stressed` aumentan un 25% el costo estimado. |
| `recoveryPerHour` | 5 puntos/hora | Recuperación lineal durante la duración que el llamador declara como recuperación. |

El cálculo combina energía inicial, desgaste, costo estimado y recuperación, y limita el resultado a 0–100. `EnergyUpdate` admite un costo observado opcional para dejar preparada su representación; aún no se obtiene del feedback ni se usa para recalibrar las reglas. El mood utilizado es el asociado a la tarea en el flujo actual, no un diagnóstico ni una inferencia clínica.

La energía inicial y sus cambios solo se conservan en memoria mientras la pantalla permanece activa; no se persisten entre reinicios. Los periodos de alta/baja energía de `UserProfile` y su historial horario aún no modifican este cálculo. Se acepta un instante de actualización para contabilizar tiempo, pero no se estima disponibilidad por horario ni se crean espacios.

### Generador de espacios disponibles

La pieza 4 está implementada en `AvailableSlotGenerator` como componente de dominio independiente. Recibe explícitamente la tarea objetivo, el `UserProfile`, la agenda como colección de `Task` y un `DateTime now` controlado. Devuelve una lista inmutable de `AvailableSlot`, cada uno con inicio, fin y duración disponible. Cada resultado representa la ventana libre completa; no fija un inicio para la tarea ni selecciona la mejor opción.

Las fuentes de tiempo son las estructuras ya existentes, sin crear otro calendario:

- `UserProfile.usualAvailability` define los intervalos semanales candidatos.
- `UserProfile.fixedRoutines` aporta bloqueos recurrentes.
- Las tareas de la agenda con fecha y hora asignadas bloquean según `durationMinutes`; los eventos usan el mismo modelo `Task` y no necesitan una estructura paralela.
- Una tarea agendada sin hora ocupa conservadoramente el día completo. Una tarea con hora pero sin fecha hace que el generador devuelva una lista vacía, porque no puede ubicarse ese bloqueo de forma segura.
- Las tareas completadas no bloquean espacios futuros. Las tareas sin fecha asignada no constituyen bloqueos horarios.

Las reglas aplicadas son duración suficiente, no solapamiento (extremos coincidentes sí se permiten), disponibilidad explícita, deadline no excedido, descarte de tiempos pasados y rechazo de la tarea objetivo si ya tiene cualquier dato de horario asignado. Las disponibilidades y bloqueos superpuestos o contiguos se fusionan para evitar duplicados y huecos falsos; los rangos que cruzan medianoche se forman al unir rangos de días consecutivos. El horizonte está centralizado en `AvailableSlotGenerator.defaultHorizonDays` y comienza con 14 días.

Si falta disponibilidad, duración o hay un deadline vencido, agenda ambigua o ninguna ventana suficientemente larga, el resultado es vacío; nunca se inventan horas. No existe hoy un modelo de eventos externo ni integración con calendarios, por lo que esas ocupaciones no pueden considerarse. Si la tarea no tiene duración estimada, no se puede justificar que un espacio sea suficientemente largo y se devuelve vacío.

La pieza 3 no ofrece una consulta de energía para un instante futuro: `EnergyCalculator` actualiza energía al completar una tarea. Por eso `AvailableSlot` no lleva una estimación energética y el generador no duplica esa lógica. No se aplica scoring, no se ordenan ventanas y no se modifica ni persiste la agenda.

### Función de puntuación

La pieza 5 está implementada en `SlotScorer`, que recibe `Task`, `AvailableSlot`, `UserProfile`, agenda, hora de referencia y, opcionalmente, `EnergyState`. Devuelve `SlotScoreBreakdown` con score total, puntuación normalizada de cada componente, aporte ponderado, datos energéticos proyectados y campos neutralizados. Es determinista para las mismas entradas y configuración.

La fórmula y los pesos iniciales se centralizan en `SlotScoringWeights`:

| Componente | Peso |
| --- | ---: |
| Prioridad | 0.30 |
| Compatibilidad energética | 0.25 |
| Urgencia | 0.20 |
| Satisfacción esperada | 0.15 |
| Preferencias | 0.10 |

Los pesos se validan para que sean no negativos y sumen 1. El resultado ponderado se limita a 0–100.

Normalización y datos ausentes:

- Prioridad 1–3 se convierte linealmente con `(importance - 1) / 2 * 100`; un valor ausente o fuera de ese rango recibe el neutral 50.
- `Task.satisfaction` no tiene escala establecida ni control de entrada en la app. `SlotScoringConfig` ofrece una escala inicial configurable de 1–5; valores ausentes o fuera del rango configurado reciben 50. Esta escala es provisional y requiere validación del proyecto, no cambia el modelo almacenado.
- Urgencia es 50 sin deadline. Con deadline usa una caída lineal desde 100 al momento de vencimiento hasta 0 a siete días o más; el horizonte se puede configurar. Los deadlines vencidos invalidan temporalmente el candidato y fuerzan score total 0.
- Compatibilidad energética proyecta el estado al inicio del slot reutilizando `EnergyCalculator.update` y calcula el costo reutilizando `estimateTaskCost`. La razón energía proyectada/costo se limita a 0–100; energía suficiente da 100 y energía insuficiente reduce el componente, sin invalidar el candidato. Si falta energía, complejidad positiva o el estado es posterior al slot, se usa 50 y se informa la entrada neutralizada.
- Preferencias temporales puntúan la proporción de la duración que coincide con horas preferidas y penalizan proporcionalmente el solapamiento con horas evitadas. Preferencias de distribución consideran espaciamiento de tareas, agrupación por categoría, alternancia de complejidad y la pausa entre el fin de la tarea anterior asignada y el inicio candidato. Los subcomponentes disponibles se promedian; sin preferencias se usa 50. `maximumConsecutiveHighEffortTasks` aporta neutral 50 porque el proyecto no define una escala para clasificar qué complejidad es “alto esfuerzo”.

El scorer verifica duración, que el slot empiece desde `now`, que la tarea no esté completada/programada y que pueda terminar antes del deadline. Si falla una guarda devuelve `isTemporallyValid: false`, motivo y score 0. La validez completa de disponibilidad y no-solapamiento sigue siendo responsabilidad de `AvailableSlotGenerator`; el scorer no sustituye ni repite esas reglas.

#### Verificación visual temporal

En modo debug, al final del dashboard aparece el botón “Scoring temporal · debug”. Abre `SlotScoringDebugPanel` con tarea, perfil, energía y disponibilidad de muestra; permite variar prioridad, complejidad, satisfacción, mood, deadline y energía, y muestra todas las ventanas junto al total y el aporte de cada componente. No usa tareas reales, no persiste datos y no representa la futura selección de tres recomendaciones. En release el acceso no se muestra.

## Historial del desarrollo del MVP

### Antes de las piezas 1 y 2

El README solo contenía el nombre del proyecto y una descripción. La aplicación ya tenía el modelo `Task`, su repositorio local, captura de tareas, interpretación heurística de fechas/horas, dashboard, clasificación de prioridades y registro de completitud con feedback energético. No se encontró un planificador de horarios ni el sistema de tres recomendaciones descrito en el MVP.

### Pieza 1: Perfil del usuario

- Se agregó `UserProfile` como modelo separado y extensible, sin clasificar rígidamente a las personas por ocupación o cronotipo.
- Se representaron los horarios mediante enums de día y minutos del día en vez de strings estructurados.
- Se separaron preferencias declaradas por la persona del historial que podrá actualizar el algoritmo.
- Se agregó persistencia local con una abstracción inyectable y una clave independiente para no acoplar el perfil al repositorio de tareas.
- Se probó serializar, guardar y volver a cargar preferencias e historial, además del caso sin perfil.
- No se desarrolló cálculo de energía, generación de espacios, scoring, recomendaciones, replanificación ni aprendizaje automático.

### Pieza 2: Modelo de tarea

- Se inspeccionaron los usos del modelo en entrada manual, NLP, dashboard, tarjetas, completitud y repositorio.
- Se conservó el modelo existente y no se agregaron campos, porque la información necesaria ya estaba representada.
- Se aclararon los comentarios de prioridad, complejidad, satisfacción esperada, duración estimada, horario, origen y resultado.
- Se amplió la prueba del repositorio para verificar que deadline, complejidad, satisfacción, ánimo, categoría, origen algorítmico y explicación sobreviven a una recarga.
- No se implementó ninguna regla de energía, scoring, recomendación o replanificación.

### Pieza 3: Modelo de energía

- Se agregó `EnergyState` como valor actual acotado a 0–100 y `EnergyUpdate` como resultado explicable de un cambio.
- Se agregó `EnergyRules` para centralizar desgaste por hora, costo por complejidad, multiplicadores por mood y recuperación; `EnergyCalculator` aplica esas reglas de manera determinista.
- Se integró una entrada mínima de energía en la métrica Energía ya existente del dashboard, reemplazando el valor visual fijo por un nivel reportado por el usuario.
- Al completar una tarea, si hay un nivel informado, la pantalla calcula el desgaste transcurrido y el costo según la complejidad y el mood asociados a esa tarea. No modifica el feedback existente ni guarda automáticamente el estado.
- Se agregaron pruebas unitarias para rangos, costos, tiempo, mood, recuperación y combinación de factores, y un test de widget para reportar el nivel inicial.
- No se conectaron los patrones horarios del perfil ni se implementó persistencia energética, aprendizaje, planificación o replanificación.

### Pieza 4: Generador de espacios disponibles

- Se agregó `AvailableSlot` como intervalo de fecha/hora y `AvailableSlotGenerator` como componente independiente que recibe tarea, perfil, agenda y reloj de referencia.
- Se reutilizaron `usualAvailability`, `fixedRoutines` y los horarios existentes en `Task`; no se creó un modelo de calendario ni se modificó `Task` o `UserProfile`.
- Se centralizó el horizonte inicial en 14 días y se implementaron recorte al instante actual y al deadline, exclusión de tareas objetivo ya agendadas, duración mínima y resta de bloqueos.
- Se fusionan ventanas traslapadas o consecutivas, incluidas las que representan un intervalo que continúa después de medianoche.
- Ante disponibilidad vacía, duración faltante, deadline vencido o agenda con una hora imposible de ubicar por falta de fecha, se devuelve una lista vacía.
- La pieza no calcula energía por candidato porque el calculador actual no ofrece energía futura; tampoco puntúa, selecciona, agenda ni modifica la interfaz.
- Se agregaron 17 pruebas unitarias para duración, eventos/tareas agendados, rutinas, deadline, horas pasadas, búsqueda entre días, rangos nocturnos y casos de datos ausentes o ambiguos.

### Pieza 5: Función de puntuación

- Se agregó `SlotScorer` independiente del generador y de la interfaz, con pesos centralizados y desglose ponderado.
- Se implementaron normalizaciones de prioridad, satisfacción provisional, urgencia, compatibilidad energética reutilizada y preferencias temporales/de distribución.
- Datos ausentes o inválidos usan el valor neutral 50 y quedan enumerados en el desglose; slots temporalmente inválidos reciben score total 0 con motivo.
- Se añadió una herramienta visual efímera disponible solo en modo debug; no altera agenda ni guarda tareas.
- Se agregaron pruebas unitarias de fórmula, pesos, determinismo, preferencias, energía y guardas, además de una prueba del panel debug.
- No se implementó la selección de las tres mejores opciones ni se actualiza `Task.aiReason`.

## Incidencias, decisiones y límites conocidos

No se registraron fallos de compilación en la validación final de la pieza 5. Durante la integración del panel debug, una prueba falló porque esperaba el encabezado de resultados antes de desplazar su lista; se cambió a `scrollUntilVisible`. Otra prueba existente detectó que el botón temporal desplazaba el contenido inicial del dashboard; se movió al final de la lista. El test focal del scorer también llevó a manejar duración faltante de forma neutral, sin excepción. La validación final de la pieza 5 reportó 58 pruebas aprobadas, análisis estático sin incidencias y compilación Web correcta.

Los hallazgos corregidos o pendientes fueron de semántica y cobertura, no errores de ejecución:

1. El comentario anterior de `satisfaction` decía que se usaba para inferir `mood`, pero el código conserva ambos campos y la interfaz usa el enum `mood`. Se corrigió el comentario sin cambiar API ni datos persistidos.
2. La prueba de tareas cubría persistencia básica y completitud, pero no todos los metadatos de planificación. Se añadió cobertura de ida y vuelta JSON para esos campos.
3. La interfaz etiqueta el ánimo mostrado como “Satisfacción”, aunque el entero `satisfaction` está separado y no se captura. Se dejó documentado como decisión funcional pendiente para no alterar la UI dentro de la pieza 2.
4. Los rangos semanales del perfil no modelan excepciones por fecha. Los intervalos nocturnos deben representarse como rangos de días adyacentes, que el generador fusiona cuando sus extremos coinciden.
5. No existe una fuente externa de eventos/calendario. El generador solo puede bloquear rutinas y tareas con los datos presentes en el proyecto.
6. `satisfaction` no tiene escala ni captura en el flujo actual; 1–5 es una escala provisional configurable en el scorer.
7. El perfil no define umbral de complejidad para “alto esfuerzo”; por ello, esa preferencia concreta no se interpreta todavía y permanece neutral.

Las estructuras históricas del perfil y el costo observado son preparación de datos, no aprendizaje automático. Falta definir reglas, ventanas de observación, manejo de muestras y actualización del perfil cuando se implemente la pieza 7.


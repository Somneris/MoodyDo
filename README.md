# MoodyDo

MoodyDo es una aplicación Flutter de planificación personal. Recomienda **cuándo** hacer cada tarea teniendo en cuenta:

- prioridades;
- disponibilidad;
- energía;
- preferencias;
- resultados anteriores.

Es el proyecto de Trabajo de Grado. El algoritmo es **heurístico y explicable**: no hay ningún modelo de aprendizaje automático entrenado.

Este documento es el **informe de continuidad** del proyecto. Registra el estado del código verificado el **22 de octubre de 2026**, al cerrar el paso 8.

> Flujo del producto: crear tarea → analizar sus características → identificar espacios disponibles → puntuarlos → presentar hasta tres alternativas → elegir una → guardar → recoger retroalimentación → adaptar recomendaciones futuras y replanificar con confirmación.
>
> La programación manual (crear, editar, eliminar, completar y agendar a mano) se mantiene. El algoritmo complementa las decisiones del usuario y **nunca cambia la agenda sin confirmación**.

## Estado del MVP (paso 8)

| Pieza | Estado | Qué hace hoy |
| --- | --- | --- |
| 1. Perfil del usuario | **Completa** | Disponibilidad (varios rangos), rutinas fijas, periodos de energía alta/baja, preferencias de distribución e historial tipado. Se edita en *Perfil* y se persiste localmente y en Firebase. |
| 2. Modelo de tarea | **Completa** | `Task` con horario, deadline, hora deseada, flexibilidad (fija/reprogramable), prioridad, complejidad, satisfacción esperada y real, duración estimada y real, energía antes/después, resultado del intento, clave idempotente de feedback y `updatedAt`. |
| 3. Modelo de energía | **Completa** | `EnergyState` 0–100 persistido. Desgaste por hora y costo por complejidad/ánimo. Se muestra con el desgaste transcurrido y alimenta la compatibilidad energética del puntaje. |
| 4. Generador de espacios | **Completa** | Ventanas libres según disponibilidad, rutinas, agenda (toda tarea agendada bloquea), duración, horizonte de 14 días, pasado y deadline. |
| 5. Función de puntuación | **Completa** | Puntaje 0–100 explicable con seis componentes. El componente de preferencias incluye ahora el **historial aprendido** y la energía percibida. |
| 6. Tres recomendaciones | **Completa** | Mejor opción, alternativas separadas al menos 1 h y la **propuesta del usuario**: válida, ajustada o imposible, pero nunca oculta. La interfaz permite comparar y elegir, y guarda `generatedByAlgorithm` y `aiReason`. |
| 7. Feedback y replanificación | **Completa** | Feedback breve (resultado, energía, duración real, satisfacción). El aprendizaje es acotado e idempotente. Posponer o interrumpir propone un horario nuevo; un conflicto manual propone mover solo tareas reprogramables. Todo se aplica con confirmación, y mover una tarea fija exige autorización explícita. |

Lo que la auditoría inicial encontró en mal estado, y cómo se corrigió, está en [Paso 8 — Registro de avance](#paso-8--registro-de-avance).

## Ejecutar la aplicación

Requisitos: Flutter 3.44 (Dart ^3.12). Plataformas del repositorio:

- Android: hay carpeta `android/`, pero en el equipo de desarrollo falta el SDK.
- Web: la carpeta `web/` está ignorada en git, pero existe localmente.

No hay carpetas de iOS ni de escritorio.

```powershell
flutter pub get
flutter run -d edge                                    # o chrome / un dispositivo Android
flutter run -d edge --dart-define=MOODYDO_DEMO=true    # modo demostración (datos sintéticos en memoria)
flutter build web --release
flutter build apk --debug                              # requiere Android SDK
```

**Modo demostración.** Carga el escenario sintético de un mes **en memoria**: nunca escribe en el almacenamiento real ni en Firebase, y los datos desaparecen al cerrar la app. Sirve para revisar la interfaz con una agenda cargada o para presentaciones.

## Pruebas

```powershell
flutter analyze
flutter test                                 # 120 pruebas
cd test/firestore_rules; npm install; npm test   # reglas de Firestore en el emulador (Java 11+)
```

| Archivo | Cubre |
| --- | --- |
| `available_slot_generator_test` | Duración, bloqueos (fijas y reprogramables), rutinas, deadlines, horizonte, medianoche y datos ambiguos. |
| `slot_scorer_test` | Normalizaciones, pesos, energía, urgencia, preferencias, determinismo e invalidez. |
| `schedule_recommendation_engine_test` | Top 3, roles, propuesta válida/ajustada/imposible, propuesta en el pasado o tras el deadline, no solapar reprogramables. |
| `agenda_replanner_test` | Posponer/interrumpir, conflictos, tareas fijas nunca movidas, sin espacio viable, determinismo. |
| `profile_learning_test` | Primera muestra, duplicados, completadas/incompletas, límites por actualización y totales, duración, efecto acotado en el puntaje. |
| `app_controller_test` | Casos de uso: recomendar y guardar, propuesta manual, feedback y reinicio, reabrir, replanificación con confirmación, fallo de escritura, persistencia de energía, racha. |
| `sync_service_test` | Sin conexión con cola persistente tras reinicio, deduplicación, dos dispositivos con la escritura más nueva ganando, borrados sin resurrección, unión de cuentas, perfil y modo local. |
| `month_scenario_test` | Escenario de un mes: las 10 validaciones del paso 8 y el informe `test/scenarios/month_report.md`. |
| `heavy_agenda_test` | Interfaz con ~80 tareas: navegación y desplazamiento sin errores. |
| `widget_test` | Resumen, sincronía del header fotograma a fotograma, energía, tarea rápida, flujo de recomendación (con y sin disponibilidad), cancelar, completar y deshacer, posponer con replanificación, eliminar, tema, perfil, pantalla ancha y teléfono pequeño con texto al 130 %. |
| `test/firestore_rules/rules.test.mjs` | El dueño lee y escribe; otro usuario o un usuario sin sesión no puede; validación de forma, tamaño y sello del servidor. |

### Resultados de la última verificación (22-oct-2026)

- `flutter analyze`: **sin incidencias**.
- `flutter test`: **120 de 120 aprobadas**.
- Reglas de Firestore en el emulador (`firebase-tools` 13 y Java 26): **6 de 6 aprobadas**.
- `flutter build web --release`: **correcto**. Los shaders compilan.
- `flutter build apk`: **no ejecutado**, porque el equipo no tiene Android SDK (`flutter doctor`). Queda pendiente verificarlo en un equipo con Android Studio.
- Revisión visual: capturas con Edge headless en 390×844 y 1280×800, en temas oscuro y claro, comparadas con la referencia. **No** se ha probado en un teléfono físico, así que no se afirma la fluidez en dispositivos reales.

## Arquitectura

```
lib/
  models/      Task, UserProfile, EnergyState
  algorithm/   energía, generador de espacios, scorer, motor de recomendaciones,
               replanificador, aprendizaje, racha/logros, saludos
  services/    TaskRepository, UserProfileRepository, AppSettingsRepository,
               Haptics, almacenamiento en memoria
  sync/        RemoteStore (interfaz), FirestoreRemoteStore, IdentityService,
               FirebaseIdentityService, SyncService, arranque de Firebase
  state/       AppController (estado + casos de uso, provider)
  screens/     ShellScreen, Home, Calendario, Racha, Perfil, flujos de interacción
  widgets/     sistema visual: esfera, fondo, header, navegación, tarjetas, hojas
  motion/      MotionScope, carga de shaders, reloj ambiental pausable
  demo/        escenario de un mes y modo demostración
shaders/       orb.frag (esfera), ambient.frag (fondo)
firestore.rules, firebase.json, firestore.indexes.json
```

- **Separación de capas.** Las pantallas solo leen el estado de `AppController` y llaman a sus casos de uso. `AppController` usa los repositorios y los motores del algoritmo. Ningún widget consulta la base de datos. `screens/flows.dart` coordina hojas, confirmaciones y mensajes sin reglas de negocio.
- **Local-first.** La fuente de verdad del dispositivo es el almacenamiento local (`SharedPreferences`). Firebase es una réplica que se sincroniza en segundo plano.
- **Inyección.** Repositorios, reloj, sincronización y motores se inyectan. Gracias a eso las pruebas usan almacenamiento en memoria y relojes fijos.

## Algoritmo heurístico

1. **Espacios disponibles** (`AvailableSlotGenerator`): disponibilidad semanal, menos rutinas fijas y tareas agendadas no completadas, recortado a `now`, al deadline y al horizonte, y filtrado por duración.
2. **Candidatos** (`ScheduleRecommendationEngine`): cada ventana se recorre en pasos de 30 min y cada candidato se puntúa con `SlotScorer`.
3. **Puntaje** (0–100, pesos en `SlotScoringWeights`):

   | Componente | Peso | Base |
   | --- | ---: | --- |
   | Prioridad | 0,25 | importancia 1–3 |
   | Compatibilidad energética | 0,20 | energía proyectada al inicio frente a costo de la tarea |
   | Urgencia | 0,18 | cercanía del deadline (7 días) |
   | Hora deseada | 0,15 | distancia a `preferredStartAt` |
   | Satisfacción esperada | 0,12 | escala 1–5 |
   | Preferencias | 0,10 | horas preferidas o evitadas, distribución, **energía percibida** y **historial aprendido** |

   Un dato ausente vale 50 (neutral) y queda listado en `neutralizedInputs`.
4. **Selección**: la mejor opción, más alternativas separadas al menos 1 h. La propuesta del usuario (hora manual del borrador) se evalúa así:
   - **válida** si cabe en una ventana libre;
   - **ajustada** al inicio libre más cercano si cae en su disponibilidad pero está ocupada;
   - **imposible**, visible pero no seleccionable, si está fuera de la disponibilidad o en el pasado.

   Cada opción lleva una explicación generada a partir de su desglose.
5. **Retroalimentación** (`ProfileLearning`):
   - Cada intento suma una muestra a la energía por franja, a la compatibilidad categoría-hora (energía + satisfacción + resultado) y a la duración estimada frente a la real.
   - Con 3 o más muestras la franja se considera aprendida. Desde ahí cada actualización mueve el promedio ±0,05 como máximo y el desvío acumulado no supera ±0,20.
   - El feedback se registra una sola vez (`feedbackKey`).
   - Como el aprendizaje vive en un componente de peso 0,10, su efecto sobre el puntaje total está acotado: la prueba lo verifica en ≤ 10 puntos.
6. **Replanificación** (`AgendaReplanner`):
   - Posponer o interrumpir busca un horario posterior para esa tarea.
   - Un conflicto manual mueve solo las tareas reprogramables que chocan.
   - La agenda resultante se valida con el generador, así que no se crean conflictos nuevos.
   - Una tarea fija solo aparece en una propuesta si es la tarea pospuesta, marcada para pedir autorización.
   - Nada se aplica sin confirmación.

## Persistencia local y remota

### Local (`SharedPreferencesAsync`)

| Clave | Contenido |
| --- | --- |
| `moodydo.tasks.v1` | Lista JSON de `Task`. Lee también el formato antiguo (`isCompleted`). Los campos nuevos son opcionales: los datos previos siguen cargando. |
| `moodydo.tasks.tombstones.v1` | Lápidas `{id: borradoEnMs}` para no resucitar tareas borradas sin conexión. |
| `moodydo.user_profile.v1` / `.updated_at.v1` | Perfil JSON y la fecha de su última modificación local. |
| `moodydo.settings.v1` | Tema, háptica, nombre visible y último nivel de energía. Es local y **no** se sincroniza. |
| `moodydo.sync.queue.v1` / `cursor.v1` / `owner.v1` | Cola de cambios pendientes, cursor de descarga y `uid` dueño de los datos locales. |

Escritura segura: el repositorio escribe en disco **antes** de actualizar su caché. Si falla, la memoria y el disco no divergen.

### Remota (Cloud Firestore)

```
users/{uid}                 { profile: {...}, profileUpdatedAtMs, schemaVersion, syncedAt }
users/{uid}/tasks/{taskId}  { ...Task JSON, updatedAtMs, deletedAtMs|null, syncedAt }
```

- La racha y los logros se derivan de las tareas, así que no se duplican en la base.
- `updatedAtMs` sirve para resolver conflictos ("la escritura más reciente gana" por documento).
- `syncedAt` es la hora del **servidor** y actúa como cursor de descarga incremental, de modo que un reloj de dispositivo desajustado no hace perder cambios.
- `deletedAtMs` es la lápida de un borrado.

### Sincronización (`SyncService`)

- Cada escritura local se encola. Hay una operación por entidad (deduplicada) y la cola se persiste: sobrevive a reinicios y a la falta de conexión.
- Al sincronizar:
  1. Se sube la cola. Cada subida va en una transacción que **solo escribe si la copia remota no es más nueva**. Si se rechaza, se fuerza una descarga completa para traer la versión ganadora.
  2. Se descargan los cambios posteriores al cursor y se fusionan con LWW.
  3. Los cambios locales aún pendientes ganan hasta que se suben.
- Estados visibles en *Perfil*: solo local, respaldo desactivado, sincronizando, sincronizado, pendiente (sin conexión, con el número de cambios en cola) y error.
- Los fallos se reintentan con espera exponencial (2 s → 5 min). Ningún fallo borra datos locales.

### Identidad sin registro obligatorio

Se eligió **Firebase Auth anónimo con vinculación posterior**:

- **Al abrir la app** se crea una identidad anónima y empieza el respaldo, sin pedir datos.
- **"Vincular correo"** convierte la cuenta anónima en permanente (`linkWithCredential`). El `uid` se mantiene y no se migra nada; esto es lo que permite usar los datos en otro dispositivo.
- **"Entrar a mi cuenta"** sirve cuando el correo ya existe, por ejemplo en un teléfono nuevo. Los datos locales se suben a esa cuenta y se descargan los suyos: se unen y nada se borra.
- **Cerrar sesión** conserva los datos locales y detiene la sincronización hasta "Activar respaldo".

Limitaciones de esta opción:

- Si se desinstala la app **sin haber vinculado** un correo, la cuenta anónima es irrecuperable.
- La resolución por documento (LWW) puede descartar una edición concurrente más antigua del mismo elemento.
- El perfil se resuelve como un único documento.

### Seguridad

- `firestore.rules`: cada usuario (también los anónimos) solo lee y escribe su propio árbol `users/{uid}`. Se valida:
  - la forma de los documentos (campos permitidos, tipos y título de 500 caracteres como máximo);
  - que `syncedAt` sea `request.time`.

  Todo lo demás está denegado. Verificado en el emulador (6 de 6).
- `lib/firebase_options.dart` es un **marcador** hasta ejecutar `flutterfire configure`. La configuración que genera esa herramienta es pública y se puede versionar. **Nunca** deben incluirse claves de cuentas de servicio.

## Configurar Firebase (pasos manuales pendientes)

El código, las reglas y las pruebas están listos, pero **no se ha conectado un proyecto real**: el entorno de desarrollo no tiene acceso a la consola. Sin estos pasos, la app funciona completa en modo local y *Perfil* muestra "Solo en este dispositivo".

1. Crear un proyecto en <https://console.firebase.google.com>.
2. Habilitar **Authentication → Método de acceso** con *Anónimo* y *Correo electrónico/contraseña*.
3. Crear **Firestore Database** en modo producción y elegir la región.
4. Instalar las herramientas: `npm i -g firebase-tools` y `dart pub global activate flutterfire_cli`, y después `firebase login`.
5. En la raíz del proyecto, `flutterfire configure` con Android y Web. Esto reemplaza `lib/firebase_options.dart` y añade `android/app/google-services.json`.
6. Publicar las reglas: `firebase deploy --only firestore:rules --project <id>`.
7. Ejecutar la app, abrir *Perfil* y comprobar que aparece "Respaldo anónimo activo". En la consola debe verse `users/{uid}/tasks`.
8. (Opcional) Volver a ejecutar las pruebas de reglas: `cd test/firestore_rules && npm install && npm test`.

## Sistema visual y animaciones

La referencia de la interfaz es `lib/references/WhatsApp Image 2026-10-22 at 4.49.09 PM.jpeg`.

- **Tema** (`lib/theme/app_theme.dart`):
  - Tokens `MoodyColors` en variante oscura (principal) y clara, que se alternan con la píldora sol/luna y se recuerdan.
  - Paleta: azul profundo `#07152A`, azul eléctrico `#3D8BFF`, cian `#4FD1E8`, hoja `#3FD68F`, y acentos cálidos solo para racha y prioridad.
  - Superficies sólidas con **sombra plana de un color** desplazada 3–5 px y un brillo superior tenue. Los bordes solo aparecen en campos, chips y contornos de baja opacidad.
- **Estructura** (`ShellScreen`):
  - Fondo ambiental único.
  - Header con tema, marca y perfil arriba a la derecha.
  - Secciones Calendario · MoodyDo · Racha en un `PageView` con keep-alive.
  - Barra de entrada integrada y navegación inferior curva con líneas de luz.
  - En pantallas de 900 px o más: navegación lateral y composición a dos columnas con un ancho máximo de 1100 px.
- **Pantallas**:
  - **Inicio**, fiel a la referencia: esfera, saludo, métricas, "En este momento", progreso, tareas de hoy y sin fecha.
  - **Calendario**: semana con indicadores de carga, agenda del día y tareas sin fecha.
  - **Racha**: racha actual y mejor, constancia, mapa de 5 semanas, duración estimada frente a real y logros.
  - **Perfil**: nombre, tema, vibración, sincronización, disponibilidad, rutinas, energía percibida y distribución.
  - **Hojas**: detalle, edición, recomendaciones comparables, feedback, replanificación, energía y disponibilidad.
  - Estados vacíos, de carga y de error.
- **Corrección del header.** Al saltar entre Calendario y Racha, el `PageView` pasaba por Inicio y `onPageChanged` sobrescribía el índice. Ahora existe una única fuente de verdad (`ValueNotifier`) y los eventos intermedios se ignoran durante un salto programático. Además, el título usa ranuras laterales de ancho fijo, así que queda siempre centrado. Una prueba lo verifica fotograma a fotograma.
- **Esfera** (`shaders/orb.frag` + `MoodyOrb`). Un solo pase de shader de fragmentos dibuja:
  - una nebulosa animada (fbm de ruido 3D sobre la normal rotada) con vetas cian, verde y violeta;
  - luz difusa móvil, especular y fresnel;
  - halo, anillo y pedestal.

  Reacciona así:
  - la **energía** cambia el matiz verde y el brillo;
  - el **progreso** del día cambia la intensidad del halo;
  - **completar una tarea o aplicar una replanificación** produce un destello (`celebration`);
  - **tocarla** produce un pulso y una frase nueva.

  Los cambios se interpolan durante 0,9 s. La "respiración" del radio es continua.
- **Fondo** (`shaders/ambient.frag` + `AmbientBackground`): degradado profundo con tres campos de luz que recorren órbitas lentas de Lissajous (40–60 s). El tiempo es continuo y no hay reinicios. Lleva un tramado para evitar bandas.
- **Coste y decisiones**:
  - Se compararon tres técnicas:
    - `CustomPainter` con degradados: era la anterior; creaba 3 shaders y aplicaba un blur por fotograma.
    - Lottie / recursos animados: añaden una dependencia y no reaccionan al estado.
    - `FragmentProgram`.
  - Se eligió **`FragmentProgram`**: es nativo de Flutter, no añade dependencias, hace una sola pasada en la GPU y admite parámetros de estado.
  - El fondo se pinta una sola vez para todas las secciones, dentro de un `RepaintBoundary`, a ~30 fps.
  - El reloj se detiene con `TickerMode` y cuando la app va a segundo plano.
  - Con "reducir movimiento" del sistema, o con `ambientMotion: false`, se dibuja un único fotograma.
  - Si un shader no carga, hay pintores de respaldo con la misma composición.
  - Los shaders se recompilan con `flutter build` y su mantenimiento se limita a dos archivos GLSL comentados.
- **Microinteracciones**: presión con escala en tarjetas, check animado, indicador de navegación, transiciones del header y la frase, y progreso animado.
- **Háptica** (`services/haptics.dart`, `HapticFeedback`). Solo funciona en Android e iOS y respeta los ajustes del sistema; en web y escritorio no hace nada. Se puede desactivar en *Perfil*. Eventos:
  - `selectionClick` al cambiar de sección, tocar la esfera o cambiar el tema;
  - `lightImpact` al elegir una recomendación, guardar la energía o guardar el perfil;
  - `mediumImpact` al completar una tarea o confirmar una replanificación.

## Escenario de validación de un mes

`lib/demo/month_scenario.dart` es determinista (semilla 2026, reloj controlado) y usa los **mismos casos de uso** de la app.

**Datos del escenario:**

- rutinas (clases, trabajo, almuerzo);
- eventos fijos semanales y un evento reprogramable (gimnasio);
- unas 60 tareas con distintas duraciones, prioridades, deadlines y horas deseadas;
- completadas, pospuestas e interrumpidas;
- energía y satisfacción variables;
- sábados con poca disponibilidad;
- conflictos deliberados;
- días de viaje sin espacios viables.

La "persona simulada" rinde mejor en la mañana para Estudio y subestima su duración en un 20 %.

**Validaciones que comprueba `test/month_scenario_test.dart`:**

1. Nada agendado por el algoritmo se solapa ni queda fuera de la disponibilidad o las rutinas.
2. Las propuestas del usuario se evalúan: 11 evaluadas y 5 respetadas tal cual; el resto se ajustó por conflicto.
3. Toda tarea agendada por el algoritmo tiene una explicación.
4. Las tareas fijas no se mueven sin autorización: 0 movidas, y 1 propuesta no autorizada por la persona simulada.
5. La replanificación no introduce conflictos.
6. El feedback se registra sin duplicados y los contadores coinciden.
7. Repetir el escenario produce exactamente el mismo resultado.
8. Los datos persisten al recrear el controlador.
9. Los fallos de conexión no pierden información (`sync_service_test`) y una escritura local fallida no deja estados inconsistentes (`app_controller_test`).
10. La interfaz funciona con la agenda cargada (`heavy_agenda_test`). La fluidez en dispositivos reales **no se ha medido**.

**El historial aprendido refleja los patrones ocultos:**

- en Estudio, la compatibilidad en la mañana es mayor que en la tarde;
- la duración real de Estudio es mayor que la estimada.

**Métricas sintéticas** (`test/scenarios/month_report.md`; **no** describen el uso de personas reales):

| Métrica | Valor |
| --- | ---: |
| Tareas creadas / agendadas con recomendación | 60 / 57 |
| Sin espacio viable | 3 |
| Intentos: completadas · pospuestas · interrumpidas | 55 · 6 · 8 (79,7 % completadas) |
| Error absoluto medio de duración | 5,5 min |
| Satisfacción media reportada | 3,92 / 5 |
| Replanificaciones propuestas / aplicadas | 21 / 20 |
| Conflictos detectados / resueltos manualmente | 9 / 4 |

## Limitaciones conocidas y pendientes para la entrega

- **Firebase sin proyecto real conectado.** Hay que completar los [pasos manuales](#configurar-firebase-pasos-manuales-pendientes) y probar la sincronización entre dos dispositivos reales.
- **Android sin compilar en este entorno.** Falta el Android SDK. El wrapper de Gradle se había actualizado a 9.7.1 con AGP 9.0.1 antes del paso 8; hay que verificarlo con `flutter build apk`.
- **Sin prueba en teléfono físico.** Faltan la fluidez de la esfera y el fondo, la háptica y las safe areas reales. Las capturas se hicieron en Edge headless con renderizado por software.
- **Tipografía.** Outfit se descarga en tiempo de ejecución (`google_fonts`). Sin conexión en el primer arranque se usa la fuente del sistema. Se puede empaquetar en `assets/google_fonts/`.
- **Resolución de conflictos.** LWW por documento usando el reloj del dispositivo para `updatedAtMs`. El perfil es un único documento.
- **Cuentas.** La cuenta anónima se pierde si se desinstala sin vincular. No hay recuperación de contraseña ni inicio con Google: Google requiere SHA-1 y configuración en la consola.
- **Algoritmo.**
  - La satisfacción esperada usa una escala provisional de 1–5.
  - `maximumConsecutiveHighEffortTasks` sigue neutral porque falta definir qué es "alto esfuerzo".
  - Los rangos semanales no admiten excepciones por fecha.
  - No hay integración con calendarios externos.
- **Validación con personas reales.** Las métricas del escenario son sintéticas. La evaluación del Trabajo de Grado requiere un piloto con usuarios.

## Decisiones técnicas

| Decisión | Justificación |
| --- | --- |
| `AppController` con `provider` (ya declarado) | Saca la lógica de los widgets sin añadir dependencias y permite probar los casos de uso sin interfaz. |
| Toda tarea agendada bloquea su franja | Una recomendación nunca crea solapamientos. Mover una reprogramable es una decisión explícita (replanificación confirmada). |
| El aprendizaje entra por el componente de preferencias (10 %) | Adapta las recomendaciones de forma explicable y con efecto acotado, sin cambiar los pesos validados en la pieza 5. |
| Shaders de fragmentos para la esfera y el fondo | Calidad visual alta con un solo pase de GPU, sin dependencias externas y reactivo al estado. Tiene respaldo sin shaders. |
| Local-first con cola persistente | La app nunca depende de la red. La cola ofrece reintentos seguros y deduplicación. |
| Cursor con la hora del servidor; LWW con `updatedAtMs` | Las descargas incrementales no pierden cambios por relojes desajustados, y los conflictos se resuelven de forma predecible. |
| Firebase anónimo + vinculación | Permite empezar sin registrarse y conservar el mismo `uid` al vincular. |
| Se eliminaron `glassmorphism` y `flutter_animate` | No se usaban. La estética pide sombras planas, no vidrio. |
| Se añadieron `firebase_core`, `firebase_auth` y `cloud_firestore` | Son el mínimo necesario para la persistencia remota y la identidad. Las pruebas usan dobles propios, sin paquetes simuladores. |

## Componentes y modelos principales

| Ruta | Responsabilidad |
| --- | --- |
| `lib/models/task.dart` | `Task`, enums de tipo, ánimo, feedback, flexibilidad y resultado. JSON compatible con datos antiguos. Utilidades de horario (`scheduledStart`, `withoutSchedule`, `scheduledAt`). |
| `lib/models/user_profile.dart` | Perfil, rangos semanales, rutinas, preferencias e historial (`HourlyEnergyPattern`, `TaskTimeCompatibility`, `TaskDurationHistory`, `CompletionBehaviorHistory`, `ProfileFeedbackAdjustment`, `processedFeedbackIds`). |
| `lib/algorithm/*` | Generador, scorer, motor de recomendaciones, replanificador, aprendizaje, racha y logros, energía, saludo y selección de la tarea actual. |
| `lib/state/app_controller.dart` | Estado derivado (hoy, actual, progreso, racha) y casos de uso (tareas, recomendaciones, intentos, replanificación, perfil, energía, preferencias). |
| `lib/sync/*` | Interfaces remotas, Firestore, Firebase Auth, sincronización y arranque. |
| `lib/screens/*`, `lib/widgets/*` | Interfaz descrita en *Sistema visual*. |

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


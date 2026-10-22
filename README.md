# MoodyDo

Aplicación Flutter para organizar tareas teniendo en cuenta horarios, prioridades, satisfacción personal y, en las siguientes etapas, patrones de energía. El MVP de planificación se está construyendo de forma incremental con reglas heurísticas; no se ha incorporado aprendizaje automático ni un servicio externo.

Este documento registra el estado observado del código al 22 de octubre de 2026. Describe la implementación actual y los avances de las piezas 1 a 5 del MVP. No representa un historial completo de commits: el repositorio de trabajo contiene otros cambios en curso.

## Estado del MVP

| Pieza | Estado | Alcance actual |
| --- | --- | --- |
| 1. Perfil del usuario | Implementada como modelo y repositorio | Almacena contexto, disponibilidad, preferencias, rutinas e historial tipado. Todavía no está conectada a una pantalla ni a la planificación. |
| 2. Modelo de tarea | Implementada sobre el modelo existente | Conserva sus campos y serialización; se aclaró la semántica y se amplió la prueba de persistencia. |
| 3. Modelo de energía | Implementada como estado, reglas y calculador | Nivel 0–100, desgaste temporal, costo heurístico por complejidad y mood, recuperación configurable y entrada inicial en el dashboard. No persiste el estado ni aprende del perfil. |
| 4. Generador de espacios disponibles | Implementada como componente independiente | Produce ventanas factibles según disponibilidad semanal, rutinas, tareas asignadas, duración, fecha actual, deadline y horizonte configurable. No las ordena ni agenda. |
| 5. Función de puntuación | Implementada como scorer independiente | Devuelve score 0–100 y desglose por prioridad, energía, urgencia, satisfacción y preferencias. Incluye guardas temporales y una vista de debug no persistente. |
| 6. Tres mejores recomendaciones | Pendiente | No existe selección de recomendaciones top 3. |
| 7. Replanificador y sistema de feedback | Pendiente | Existe feedback básico al completar una tarea, pero no actualiza el perfil ni replanifica. |

Las piezas 1 a 5 preparan datos, ventanas factibles y su evaluación heurística. No deben interpretarse como un algoritmo de planificación ya terminado: aún faltan la selección de recomendaciones y la replanificación.

## Funcionalidad actual

- La pantalla principal permite ingresar tareas y eventos, ver actividades del día, consultar el progreso y completar o reabrir tareas.
- La entrada combina texto libre con controles para fecha, hora, categoría, prioridad y ánimo.
- `InputInterpreterService` aplica reglas sobre español para reconocer tipo, fechas y horas. Entre sus casos cubiertos hay días de semana, fechas explícitas, expresiones relativas, hora de 12/24 horas y plazos expresados con “antes de”. No es un modelo de lenguaje ni una integración externa.
- `NowSelector` elige qué actividad asignada se muestra como actual o próxima. Esta selección es una ayuda de presentación para el dashboard; no crea ni recomienda horarios.
- Al completar una tarea, la interfaz solicita feedback energético, registra la fecha de finalización y permite deshacer la completitud.
- El nivel de energía se informa desde la métrica Energía del dashboard. Una vez informado, la aplicación aplica desgaste por tiempo y costo de complejidad/mood al completar una tarea. Este estado vive en memoria durante la sesión.
- `AvailableSlotGenerator` puede consultarse como componente de dominio con una tarea pendiente, un perfil, una agenda y un instante de referencia. Aún no se conecta al flujo de creación ni guarda horarios.
- En modo debug, el dashboard ofrece “Scoring temporal · debug”, que muestra candidatos de muestra y su desglose sin leer ni modificar tareas reales.
- Favoritos y Calendario aparecen como destinos visuales, pero sus pantallas están marcadas actualmente como placeholders.

## Arquitectura y mapa del código

El proyecto está escrito en Dart con Flutter. La lógica de dominio está separada en modelos, servicios, algoritmo de presentación, pantalla y widgets. La persistencia local usa `shared_preferences`; no hay Firebase ni una base de datos remota.

| Ruta | Responsabilidad |
| --- | --- |
| `lib/main.dart` | Punto de entrada, tema Material y composición de la aplicación. Permite inyectar un `TaskRepository`, útil también en pruebas. |
| `lib/models/task.dart` | Modelo `Task`, enums de tipo/ánimo/feedback, copia inmutable y conversión JSON. |
| `lib/models/user_profile.dart` | Perfil del usuario, bloques semanales, rutinas, preferencias de distribución e historial preparado. |
| `lib/models/energy_state.dart` | Estado energético actual limitado a 0–100 y resultado explicable de una actualización energética. |
| `lib/algorithm/energy_calculator.dart` | Reglas configurables para estimar costo, desgaste temporal, recuperación y energía resultante. |
| `lib/algorithm/available_slot_generator.dart` | Genera ventanas libres factibles a partir de disponibilidad semanal, rutinas y agenda proporcionada. No puntúa ni recomienda. |
| `lib/algorithm/slot_scorer.dart` | Calcula una puntuación normalizada, aportes ponderados y motivos de neutralización/invalidez para tarea y ventana. |
| `lib/services/task_repository.dart` | Lectura, creación, actualización, eliminación y guardado local de tareas. Define una interfaz de almacenamiento para sustituir SharedPreferences en pruebas. |
| `lib/services/user_profile_repository.dart` | Lectura y guardado local del perfil con una interfaz de almacenamiento independiente e inyectable. |
| `lib/services/input_interpreter_service.dart` | Análisis heurístico del texto para generar un borrador `Task` con fecha, hora, tipo y, para eventos, deadline. |
| `lib/algorithm/greeting_engine.dart` | Frases de encabezado y selección de la tarea actual/próxima asignada para la vista principal. La frase se escoge aleatoriamente; no es el planificador del MVP. |
| `lib/screens/home_screen.dart` | Estado de la pantalla, carga y actualización de tareas, navegación y composición del dashboard. |
| `lib/theme/app_theme.dart` | Colores, gradientes, estilos de texto y contenedor visual reutilizable. |
| `lib/widgets/greeting_header.dart` | Encabezado y mensaje de bienvenida. |
| `lib/widgets/input_bar.dart` | Entrada textual, borrador de tarea, coordinación con el intérprete y guardado. |
| `lib/widgets/input_details.dart` | Controles manuales para fecha, hora, categoría, prioridad y ánimo. |
| `lib/widgets/input_preview.dart` | Vista previa del borrador y controles para retirar valores seleccionados. |
| `lib/widgets/leaf_logo.dart` | Logo y dibujo de hoja. |
| `lib/widgets/moody_orb.dart` | Esfera animada y su pintor. |
| `lib/widgets/slot_scoring_debug_panel.dart` | Panel temporal con tarea/perfil de muestra, controles de prueba y desglose de cada candidato; no persiste datos. |
| `lib/widgets/summary_cards_row.dart` | Resumen visual de métricas del día. |
| `lib/widgets/task_timeline_card.dart` | Tarjetas de tareas, prioridad, ánimo, horario, controles de completitud y formulario de feedback. |
| `lib/widgets/top_nav_menu.dart` | Navegación superior y acceso a destinos de la aplicación. |
| `test/input_interpreter_service_test.dart` | Casos de interpretación de fechas y horas en español. |
| `test/energy_calculator_test.dart` | Límites, complejidad, mood, tiempo, recuperación y combinación de factores energéticos. |
| `test/available_slot_generator_test.dart` | Duración, bloqueos, deadlines, horizonte, medianoche, horarios pasados y ausencia de disponibilidad. |
| `test/slot_scorer_test.dart` | Normalizaciones, pesos, energía, urgencia, preferencias, determinismo y candidatos inválidos. |
| `test/slot_scoring_debug_panel_test.dart` | Renderizado del panel y cambio interactivo de prioridad. |
| `test/task_repository_test.dart` | Persistencia, recarga, metadatos de la tarea y feedback de completitud. |
| `test/user_profile_repository_test.dart` | Persistencia del perfil y comportamiento cuando aún no existe uno guardado. |
| `test/widget_test.dart` | Renderizado, controles de entrada, navegación y flujo de completar/reabrir desde la interfaz. |

## Modelo de tarea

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

### Distinción de ánimo y satisfacción

El enum `mood` se usa directamente en la vista. La tarjeta actualmente presenta su valor con el rótulo “Satisfacción: …”, mientras que el campo numérico `satisfaction` es distinto y no se asigna en el flujo vigente. Esta inconsistencia de nomenclatura quedó documentada, pero no se cambió la interfaz ni se inventó una escala. Debe resolverse al acordar el significado funcional de ambos conceptos.

## Perfil del usuario

`UserProfile` está compuesto por datos proporcionados por la persona y por estructuras históricas reservadas para futuras actualizaciones heurísticas:

- `context`: enum independiente con estudiante, trabajador, ambos u otro; `otherContextDescription` permite describir el último caso.
- `usualAvailability`, `preferredTimeRanges` y `avoidedTimeRanges`: listas de `WeeklyTimeRange`, cada una con días de semana y límites en minutos desde medianoche.
- `perceivedHighEnergyPeriods` y `perceivedLowEnergyPeriods`: periodos percibidos por la persona, no una estimación calculada por el sistema.
- `fixedRoutines`: nombre y rango semanal de cada rutina fija.
- `taskDistributionPreferences`: preferencias opcionales como espaciar o agrupar tareas, alternar esfuerzo, pausa preferida y máximo de tareas exigentes consecutivas.
- `history`: contenedor de `HourlyEnergyPattern`, `TaskTimeCompatibility`, `TaskDurationHistory`, `CompletionBehaviorHistory` y `ProfileFeedbackAdjustment`. Son datos estructurados con muestras y fecha de actualización; no hay lógica que los calcule o modifique automáticamente todavía.

Los rangos se repiten semanalmente, no representan excepciones por fecha y no cruzan medianoche en un único objeto. Para cruzar ese límite se deben usar dos rangos. El modelo valida días y minutos, pero todavía no se usa para encontrar espacios ni puntuar opciones.

## Modelo de energía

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

## Generador de espacios disponibles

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

## Función de puntuación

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

### Verificación visual temporal

En modo debug, al final del dashboard aparece el botón “Scoring temporal · debug”. Abre `SlotScoringDebugPanel` con tarea, perfil, energía y disponibilidad de muestra; permite variar prioridad, complejidad, satisfacción, mood, deadline y energía, y muestra todas las ventanas junto al total y el aporte de cada componente. No usa tareas reales, no persiste datos y no representa la futura selección de tres recomendaciones. En release el acceso no se muestra.

## Persistencia

- Tareas: `TaskRepository` almacena una lista JSON en la clave `moodydo.tasks.v1` con `SharedPreferencesAsync`. Mantiene una caché en memoria y expone `TaskStorage` para pruebas o implementaciones alternativas.
- Perfil: `UserProfileRepository` almacena un objeto JSON en `moodydo.user_profile.v1`, también mediante `SharedPreferencesAsync`. Su interfaz `UserProfileStorage` y su caché permiten probarlo sin plugins de plataforma.
- No se agregó Firebase, una base de datos adicional ni migración externa.
- El repositorio del perfil está preparado, pero no se conecta aún al ciclo de vida de `HomeScreen` ni a una interfaz de edición de perfil.

## Paso 8 — Registro de avance

Esta sección registra el paso 8 a medida que avanza. Al cerrar el paso se consolida en las secciones anteriores.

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

## Pruebas y comandos

Requisitos declarados en `pubspec.yaml`: Flutter y Dart SDK compatible con `^3.12.0`.

```powershell
flutter pub get
flutter run -d chrome
flutter test
flutter analyze
flutter build web
```

Las pruebas de repositorio usan almacenamiento en memoria para no depender de SharedPreferences real durante el test. Las pruebas de widgets verifican interacciones y ausencia de excepciones de layout; las pruebas del intérprete fijan un reloj para hacer reproducibles las fechas relativas.

## Próximas etapas

El siguiente paso autorizado del MVP es la pieza 6, Generador de las tres mejores recomendaciones. Después deberá abordarse el replanificador y sistema de feedback. Este informe no implementa esas etapas ni implica autorización para comenzarlas.

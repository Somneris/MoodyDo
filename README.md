# MoodyDo

MoodyDo es una aplicación Flutter de planificación personal: la persona escribe lo que quiere hacer, y MoodyDo analiza su agenda, sus prioridades y su energía para proponerle cuándo hacerlo. **La persona siempre decide.**

Es el proyecto de Trabajo de Grado *"Algoritmo de recomendación para planificar agendas personales según prioridades, energía, satisfacción y tiempo disponible"* (Universidad del Valle).

Este documento es el **informe de continuidad** del proyecto y describe el estado verificado al **22 de noviembre de 2026**, al llevar a la app la propuesta de diseño (versión 8, en [docs/propuesta_rediseno.html](docs/propuesta_rediseno.html)).

**¿Cómo decide el algoritmo?** Está explicado en palabras y con ejemplos, sin código, en [docs/ALGORITMO.md](docs/ALGORITMO.md): qué tipo de algoritmo es, su justificación según el anteproyecto, cada flujo y un caso completo.

**Contenido**

1. [MoodyDo explicado fácil](#moodydo-explicado-fácil)
2. [Ejecutar la aplicación](#ejecutar-la-aplicación)
3. [Ajustes tras probar en el teléfono y orden del proyecto (23-nov-2026)](#reporte-ajustes-tras-probar-en-el-teléfono-y-orden-del-proyecto-23-nov-2026), [reporte del rediseño (22-nov-2026)](#reporte-del-rediseño-propuesta-de-diseño-versión-8-22-nov-2026), [el algoritmo como secretaria y la energía con reglas fijas](#reporte-el-algoritmo-como-secretaria-la-energía-con-reglas-fijas-y-los-últimos-ajustes-13-nov-2026), [de la planificación conversacional](#reporte-de-la-planificación-conversacional), [de los ajustes tras la revisión](#reporte-de-ajustes-tras-la-revisión-12-nov-2026) y [de la última ronda de mejoras](#reporte-de-la-última-ronda-de-mejoras)
   - [Qué es del algoritmo y qué es complemento](#qué-es-del-algoritmo-y-qué-es-complemento)
4. [Reporte de cambios del paso 12](#reporte-de-cambios-del-paso-12)
5. [Reporte de cambios del paso 11](#reporte-de-cambios-del-paso-11)
6. [El algoritmo a fondo](#el-algoritmo-a-fondo) (versión sin código: [docs/ALGORITMO.md](docs/ALGORITMO.md))
7. [Modelo de datos](#modelo-de-datos)
8. [Mapa del código](#mapa-del-código)
9. [Persistencia, sincronización y seguridad](#persistencia-sincronización-y-seguridad)
10. [Notificaciones y sonidos](#notificaciones-y-sonidos)
11. [Escenario de prueba y cuenta](#escenario-de-prueba-y-cuenta)
12. [Pruebas](#pruebas)
13. [Pendientes y limitaciones](#pendientes-y-limitaciones)
14. [Requisitos del anteproyecto](#requisitos-del-anteproyecto-y-estado-de-cumplimiento)
15. Registros históricos de los pasos anteriores

## MoodyDo explicado fácil

**Es como tener un amigo muy organizado que conoce tu semana.**

Le cuentas lo que quieres hacer con tus palabras: *«quiero ir a comer con Esmeralda mañana a las ocho»*. Y él piensa por ti:

- ¿Estás libre a esa hora?
- ¿Te da tiempo de llegar después de lo que tienes antes?
- ¿Ese día ya estás a reventar?
- ¿Vas a tener energía para eso?

Si todo está bien, te dice *«Está libre. ¿Lo confirmo?»*. Si no, te explica por qué y te da hasta tres opciones que sí funcionan. Tú eliges.

**Lo mejor: con el tiempo te conoce.** Si siempre dices que una salida dura una hora y siempre tardas casi dos, empieza a dejarte más margen. Si sueles mover tus tareas de estudio, te lo comenta con cariño. No te regaña ni te mueve nada sin permiso.

**No es magia ni una IA que adivina.** Son reglas claras, siempre puede explicar por qué te recomendó algo, y tus datos sirven solo para ayudarte a ti.

*En una frase: dile lo que quieres hacer y MoodyDo te ayuda a encontrar el mejor momento para hacerlo.*

## Ejecutar la aplicación

Requisitos: Flutter 3.44 (Dart ^3.12); para Android, Android SDK 36.

```powershell
flutter pub get
flutter run                                              # dispositivo Android conectado
flutter run -d edge                                      # web, solo para desarrollo
flutter run -d edge --dart-define=MOODYDO_DEMO_WEEK=true # la semana de prueba, en memoria y sin Firebase
flutter run -d edge --dart-define=MOODYDO_DEMO=true      # un mes sintético, en memoria y sin Firebase
flutter run --dart-define=MOODYDO_CLOCK=2026-11-11T07:00 # reloj de pruebas; una versión publicada lo ignora
flutter build apk --debug
```

Web en release con `channel-error ... FirebaseCoreHostApi.initializeCore`: borra `.dart_tool/flutter_build` y vuelve a compilar (es una caché vieja).

## Reporte: tutorial más corto y la nube que se ve siempre (27-nov-2026)

Ajustes pedidos por el director tras probar el tutorial.

- **Escribir:** sin «Escríbelo por mí»; hay que escribir «Estudiar mañana a las 9».
- **Volver a un paso:** el «¡Lo hiciste bien!» desaparece y la práctica se hace otra vez (`TutorialScreen._goTo`).
- **¿Qué puedes agendar?:** ya no es interactivo (el director no lograba pasar). Cuatro tarjetas de lectura en dos columnas: tarea, evento, nota y rutina (`KindsInfo`).
- **Formas de escribir:** lo entendido va arriba; cuatro formas por grupo en dos columnas, solo lo que se escribe («hoy», «a las 9», «de 8 a 9», «30 minutos», «antes del lunes», «cada martes»…), sin títulos de ejemplo. Se puede volver a la forma anterior.
- **Completar en el tutorial:** solo cómo te fue y cuánto tardó.
- **La nube del encabezado:** se ve desde el primer momento (antes esperaba 900 ms y casi nunca aparecía). Sube con una flecha si hay cambios locales, con dos flechas al revisar o bajar lo nuevo, y la nube lista un momento al terminar. Al volver a la app se sincroniza (`AppLifecycleListener` en la pantalla principal).
- **Pruebas:** `offline_badge_test.dart` nuevo y el primer arranque cubre volver a un paso y a una forma (482 en verde).

## Reporte: formas una por una y guardar sin esperar (25-nov-2026)

- **Tutorial:** tarea, evento o nota solo con su título; las formas de escribir van una por una, con «Siguiente forma».
- **Rutinas:** «de lunes a viernes», «de martes a jueves» y días seguidos sin comas («los lunes martes y sábado»).
- **Guardar:** no espera a la nube; el aviso llega cuando se confirma (`SyncService.settled`). La nube del encabezado también muestra lo que está subiendo.
- **Detalle:** la descripción vuelve a ir centrada y crece sin límite; el círculo de carga ya no se estira (481 pruebas en verde).

## Reporte: tutorial primero, formas de escribir y completar (25-nov-2026)

La suite queda en verde (480 pruebas). Se revisó con capturas en claro, en oscuro y en un teléfono pequeño.

- **Primero el tutorial**, después la configuración. Pasos nuevos: tarea, evento o nota, y las formas de escribir (una de cada grupo).
- **Intérprete:** rangos con «de/desde/entre», con a. m. y p. m. y que pasan la medianoche; «de 7 a 5» va hasta las 5 de la tarde; un rango convierte la actividad en evento. También «y media», «y cuarto», «al mediodía», «en 3 días» y duraciones sin «durante».
- **Completar:** «¿En qué momento?» (con «Ahora», sin pasar de la hora actual) y «¿Cuánto tardaste?» (con «No sé»), minutos de 1 en 1 y en el formato elegido. Las tareas gastan 3 % más 3 % por hora.
- **Guardar:** el aviso verde sale al confirmar la nube; si no, explica por qué.
- **Apariencia y formato de hora** viajan con la cuenta (`profile.preferences`). Por defecto, 12 horas.
- **Web en iPhone:** el texto de ayuda del navegador ya no se superpone y la página no se corre al abrir el teclado.

## Web publicada (Firebase Hosting)

`https://moodydo-783ef.firebaseapp.com`, en el plan Spark (sin facturación). Para actualizarla: `flutter build web --release --no-web-resources-cdn --pwa-strategy=none` y `firebase deploy --only hosting`. Para quitarla: `firebase hosting:disable`. Sin recordatorios del sistema.

Al confirmar el correo de una cuenta que ya tenía datos, primero se descargan y después se decide si falta la configuración (474 pruebas en verde).

En la web, las barras del teléfono van en negro (`servicios/barra_del_navegador.dart`). En Tu cuenta se puede vincular Google a una cuenta de correo, con el mismo correo (476 pruebas en verde).

En pantallas anchas todo va en una columna de 720 al centro (`DesignScale.columnWidth`), menos la vista del mes, que ocupa la pantalla (478 pruebas en verde).

## Versión para PC (Windows)

La misma app, compilada para web y servida desde el propio equipo (`tool/pc_launcher.dart`) en `http://localhost:8642`. Sin recordatorios del sistema ni vibración.

```powershell
flutter build web --release --no-web-resources-cdn --pwa-strategy=none
# copiar build/web a build/pc/MoodyDo/app y, junto a esa carpeta:
dart compile exe tool/pc_launcher.dart -o build/pc/MoodyDo/MoodyDo.exe
```

## Reporte: correo confirmado, Google y sin conexión (24-nov-2026)

La suite queda en verde (473 pruebas). El correo real y la ventana de Google todavía no se probaron en un teléfono.

- **Confirmar el correo:** al crear una cuenta, Firebase envía un enlace; la app sigue sola al tocarlo. Las cuentas anteriores entran igual. Es un enlace y no un código porque un código exige un servidor propio.
- **Google:** «Continuar con Google» crea la cuenta o inicia sesión, sin confirmar el correo. Para eliminar la cuenta se vuelve a elegir la de Google. Las huellas del APK están registradas en el proyecto de desarrollo.
- **Contraseña:** el enlace por correo, como antes. Si el correo entró con Google en ese teléfono, se dice que no tiene contraseña en MoodyDo.
- **Cargar la información:** al iniciar sesión, «Estoy cargando tu información» y después «Datos cargados». Sin conexión, la descarga ya no parece completa con datos de la caché.
- **Sin conexión:** un icono junto a las notificaciones, que al tocarlo dice cuántos cambios faltan; al volver la red sincroniza enseguida, lo muestra y desaparece.
- **Otros:** «No muy bien» en rojo, la energía comparada en «Ver por qué», la franja productiva fuera del Home, la línea de tiempo que no vuelve a empezar y sonido en los avisos verdes.

## Reporte: últimos ajustes (24-nov-2026)

La suite queda en verde (468 pruebas). Se revisó con capturas en claro, en oscuro y en un teléfono pequeño.

- **Rutinas:** «Reprogramar solo esta» en cada repetición, tarjetas con los días abreviados y acceso desde Listas. Al guardar, el botón gira, se ve el aviso y solo entonces se cierra la hoja y se revisan los choques. Salir de esa revisión con algo pendiente pide confirmar.
- **Espacio libre:** se marca una opción, se confirma abajo y «Ver por qué» muestra los puntos de cada pilar y cuánto cambian frente a donde está.
- **Poca energía:** «Aceptar todos los cambios», o tocar una para aceptarla, dejarla hoy o elegir otro momento. Desde «¿Confirmas?» también se puede tocar cada una.
- **Irme a dormir:** antes no decía nada de los pendientes y al día siguiente aparecían atrasados. Ahora pregunta si revisarlos o dejarlos. Después de medianoche, lo del día que empieza no cuenta como pendiente.
- **Calidad de planificación:** cambia entre la semana y los últimos 30 días (también dentro de su página) y detalla la comparación con el periodo anterior.
- **Otros:** miércoles es M, Tu cuenta sin menú y Tu racha sin «Mejor día».

## Reporte: rutinas como tareas y eventos que se repiten (24-nov-2026)

La suite queda en verde (466 pruebas). Se revisó con capturas en claro, en oscuro y en un teléfono pequeño.

- **Qué es una rutina:** una plantilla (`modelos/rutina.dart`) que prepara actividades normales: las de un mes, o tres si se repite por día del mes. Se marcan, gastan energía, cuentan en la racha y quedan atrasadas como cualquiera. Cada repetición tiene un identificador fijo, así dos teléfonos no la duplican.
- **Escribirla:** «cada martes», «todos los jueves», «los lunes», «entre semana», «cada día», «cada 15». Con números hace falta «cada» o «todos los». Si el texto dice también un día suelto, pregunta cuál vale. También está «Rutinario» al elegir el día.
- **Cambiar o quitar:** «Solo esta» o «Esta y las que siguen». Lo pasado no cambia.
- **Choques entre rutinas:** se decide una vez por patrón. Recomienda la hora más cercana libre en todos sus días; también mover la otra, no hacerla esos días o dejarlas juntas. Con actividades sueltas, la misma lista de las atrasadas.
- **En las listas** se ve lo atrasado, lo de hoy y la siguiente de cada rutina; en la Agenda, todas, en un tono más claro y con su icono.
- **Rutinas anteriores:** al abrir pasan a ser eventos que se repiten (categoría «Deberes personales», o la última si no existe).
- **Avisos del teléfono:** de las rutinas se programan dos semanas, porque Android limita las alarmas.

## Reporte: configuración inicial y descansos (24-nov-2026)

La suite queda en verde (453 pruebas). Se revisó con capturas en claro, en oscuro y en un teléfono pequeño.

- **Configuración inicial:** cambiar el nombre de una categoría por defecto ahora se guarda; las ruedas de sueño son independientes y, si el margen no cuadra, lo dice; «Preparando tu perfil» va al centro con una tarjeta a la vez.
- **Franjas:** madrugada (3–6), mañana (6–12), tarde (12–19), noche (19–24) y trasnochando (0–3); hasta 3. Las guardadas antes pasan a la que las contiene. La jornada de la tarde del algoritmo también va hasta las 19.
- **Descanso:** con ruedas. Otro se puede registrar al gastar 15 % o a las 3 horas; a 3 horas de dormir, dura máximo 1 hora.

## Reporte: descanso, sueño, logros y comparación (24-nov-2026)

La suite queda en verde (452 pruebas). Se revisó con capturas en claro, en oscuro y en un teléfono pequeño.

- **Detalle:** «Si yo lo hubiera elegido te propondría» usaba ya la nota por pilares, pero mostraba una hora sin poder abrirla. Ahora es un enlace que lleva a reprogramar, con la jornada y «Ver por qué».
- **Reprogramar:** la recomendación tiene «Ver por qué» y dice el espacio libre; la hora se sugiere solo al elegirla, porque es cuando empieza ese espacio.
- **Progreso:** compara el cumplimiento con el mismo tramo de la semana pasada, o con los 30 días anteriores. Si hay menos de 3 actividades en alguno, dice que no hay datos.
- **Descanso sin tope:** 8 % por media hora, hasta llegar a 100 %; se puede poner cualquier tiempo.
- **Sueño:** en el horario de dormir Moody lo dice, en lugar de preguntar cómo durmió. «Irme a dormir» cambia el mensaje de Moody hasta la mañana.
- **Sin energía:** «Trata de terminar por hoy» y «¿Qué vas a hacer?»: revisar con Moody, descansar, dormir o continuar.
- **Crear:** lo escrito manda sobre lo elegido; la ✕ tiene más área y el cuadro se contrae sin saltos.
- **Logros:** 13 (6 nuevos); si se consiguen varios, salen uno tras otro.
- **Rutinas:** más iconos, sin texto, desde el icono junto al título.

## Reporte: botones tranquilos, energía agotada y franja del sistema (23-nov-2026)

La suite queda en verde (449 pruebas). Se revisó con capturas en claro y en oscuro. La franja de botones y las animaciones están por comprobar en el teléfono.

- **Botones:** degradado suave del color de la pantalla, sin relieve; al presionar se encogen y se iluminan. El relieve queda solo para celebrar (la racha y los logros).
- **Energía agotada (5 % o menos):** Moody lo dice en rojo y propone pasar lo pendiente a mañana, descansar o dormir. Al completar algo y quedar en 0, sale la misma ventana. Si ya se descansó el máximo del día (16 %, una hora), solo propone dormir o mover. Lo fijo no se mueve.
- **«Ver por qué» de la mejor hora:** compara con los demás huecos del día y dice qué pilar los deja por debajo.
- **Eventos:** al asistir ya no se pide la duración.
- **Franja del sistema:** con botones de navegación queda negra y la app termina encima; con gestos, la app llega hasta abajo.
- **Colores:** naranja en lugar de café, verdes más claros, listas con la hora sin resaltar y la hoja en lo que recomendó Moody. El rayo marca la franja productiva en el encabezado, en Moody y en «Tu energía».
- **Sonido:** se quitó el de la energía que baja.

## Reporte: botones con relieve, emojis, registrar lo pasado y cuenta con dos meses (23-nov-2026)

La suite queda en verde (448 pruebas). Se revisó con capturas en claro, en oscuro y en un teléfono pequeño. Sonidos, notificaciones, franja de botones y pantalla de carga están por comprobar en el teléfono.

### Lo nuevo

- **Registrar un día que ya pasó:** al crear o reprogramar se puede elegir un día pasado (o una hora de hoy que ya pasó). No se agenda: pregunta si se hizo y lo anota. No gasta la energía de hoy ni cuenta como reprogramación.
- **Reprogramar a cualquier hora de hoy.** Antes el hueco se empujaba siempre hacia después de la hora actual. Ahora sirve entero y hay «Poner otra hora».
- **Si se mantiene la hora** sabiendo que había otra mejor, Moody no insiste con esa actividad y esa hora.
- **Cuenta de prueba con dos meses:** `lib/demostracion/escenario_de_dos_meses.dart`, `tool/export_two_months.dart` y `tool/seed_test_account.mjs`. Las credenciales no están en el repositorio.

### Correcciones

- **Detalle en claro con la app en oscuro** (al abrir una notificación): el fondo se tomaba antes de leer el tema. El tema se lee antes del primer cuadro, y Android 12 o posterior lo usa también en la pantalla de carga.
- **Menú sobre los botones del teléfono:** con botones de navegación va entero por encima.
- **Dos avisos iguales:** el segundo ya no ofrece los minutos del primero. El orden no importa (se ordenan solos).
- **Actividades cortas en el día:** el texto ya no se corta.
- **Correo sin cuenta:** al fallar el inicio de sesión se ofrece crearla. Firebase no distingue entre contraseña errada y cuenta inexistente cuando protege los correos.

### Diseño

- Botones con relieve (`boton_con_relieve.dart`): blancos en oscuro, del color de la pantalla en claro; verde solo al completar y azul al asistir. Emojis Fluent de Microsoft (MIT, `assets/emoji/LICENSE.txt`).
- El mismo ámbar en claro y en oscuro; 16 colores de categoría con tono según el fondo; mensajes breves arriba; referencias a actividades en negrita, sin comillas.
- La línea del día marca las horas y solo usa dos filas si algo se encima. Energía con su color por nivel y marca de franja productiva. Sonidos al bajar y subir la energía.
- Tutorial con inicio, retroceso y duración. Configuración: mínimo de 2 categorías, se puede borrar por debajo pero no continuar.

## Reporte: conversación directa, listas dentro de la Agenda y tutorial interactivo (23-nov-2026)

La suite queda en verde (445 pruebas). Se revisó con capturas en claro, en oscuro y en un teléfono pequeño. La fluidez, los sonidos y las notificaciones en el teléfono están por comprobar.

### Conversación

- **Sin «¿En qué jornada?»:** va directo a la recomendación. Las otras jornadas y «Otro día» están en la misma lista.
- **La parte de color queda fija** y solo se desplaza lo blanco. El texto cambia rodando.
- **Salir** pregunta «¿Seguro que quieres salir?». Las horas sugeridas van en negrilla.
- **Si ya elegiste una hora:** «Hay una mejor (x), pero esta no está nada mal (y)» o «Es la mejor opción», según la nota.

### Horas

- **Mismas ruedas en toda la app** (`ruedas_de_hora.dart`). Con 12 horas son tres: hora, minuto y a.m./p.m., que cambia sola al pasar por las 12.
- **Crear:** día, hora y duración abren cada una solo lo suyo, con el calendario en la misma hoja. Los eventos piden inicio y fin, y se ve cuál falta.

### Agenda y listas

- **Las listas viven dentro de la Agenda** y siguen ahí al cambiar de sección; tocar Agenda otra vez vuelve al calendario. Todas usan las mismas tarjetas.
- **«+» en listas y categorías.** Las notas pueden tener categoría.
- **«Lo que Moody sabe de…»** dejó de ser una página: ahora es una tarjeta dentro de la categoría.
- **La campana** se puede tocar también sobre el número, que en teléfonos pequeños la tapaba.

### Progreso, racha y logros

- **Tarjetas blancas con brillo** según el estado; la luz de la página es la de la calidad. Moody empieza a hablar con 2 días y 5 actividades (antes 7 y 10).
- **Racha:** mejor día, mejor racha, logros y semanas. Primero sale la racha y después el logro.

### Entrada y ayuda

- **Tutorial interactivo** de 7 pasos: los 6 primeros se practican. **¿Cómo funciona Moody?** empieza con un resumen que se reproduce solo, tiene un dibujo animado por sección y muestra los valores de todos los pilares.
- **Configuración inicial** corregida: mínimo de categorías, sueño en una línea, rutinas sin ejemplos y con icono.

### Rendimiento

- **Causa probable de la lentitud en oscuro:** el resplandor de toda la pantalla y las capas transparentes se volvían a pintar en cada cuadro. Ahora el resplandor está acotado, no hay capas intermedias y los puntos de la esfera se dibujan por grupos. No se ha medido en el teléfono.

## Reporte: ajustes tras probar en el teléfono y orden del proyecto (23-nov-2026)

La suite queda en verde (444 pruebas). Los comportamientos que dependen del teléfono (sonido, vibración, fluidez, la franja de abajo y la cuenta real) están por comprobar en él.

### Una sola pantalla

- **Menú:** es uno solo y no se mueve. Las listas, las páginas y las sesiones se abren debajo de él (`pantalla_principal.dart`). Dice por un momento lo que acaba de pasar («Nota guardada»), en lugar de la ventanita blanca. Los errores salen en una línea fina arriba. Ya no desenfoca el fondo.
- **Conversación dentro de Moody** (`abrir_sesion_con_moody.dart`): el menú pasa a Moody, la esfera sube, lo que había se apaga y la pregunta se enciende. Al cancelar vuelve a donde se estaba; al crear, se queda en Moody.
- **Agenda:** Mes y Semana cambian en el mismo sitio.
- **Carrete** (`carrete_deslizable.dart`): los avisos y «Lo que encontré» siguen al dedo y el alto cambia poco a poco.

### Crear y detalle

- El texto de la barra es fijo. La luz del tipo va en la vista previa.
- Tocar fuera no llega a lo de atrás. Cada ✕ borra solo lo suyo.
- Día azul, hora verde y duración amarilla. Las categorías van en dos filas y solo el día y la duración llevan «Listo». Lo que falta se marca, sin enumerarlo.
- El detalle no se cierra al guardar ni al reabrir. El día, la hora y la duración van bajo el título.
- Las rutinas se abren en una hoja desde abajo, con las ruedas a la vista.

### Completar, energía y racha

- El sonido de completar suena al confirmar; el de «Listo», al aparecer la pantalla. Tocar fuera cancela.
- Con lo primero del día, cuando baja la energía se enciende la racha y aparece su ventana con sonido.
- **Tu racha** reúne las semanas cumplidas, el mejor día y los logros. «Racha y logros» ya no existe.
- **Tu energía** es una página nueva. Se quitó la hojita que explicaba el algoritmo.

### Agenda, listas, progreso y cuenta

- En el día, la hora va a la izquierda y el título manda. «Ver» resalta unos segundos.
- Tocar una actividad del mes o la semana abre su detalle.
- «Todas» es una página; las reprogramadas pendientes van arriba; las categorías se editan con el lápiz.
- Progreso ya no tiene «Tu rendimiento», «Ver detalles» ni «Vas muy bien», que repetían lo de arriba.
- Notificaciones muestra solo lo de hoy que aún pide algo.
- El icono y el color de una categoría se guardan al momento. En Sueño, Franjas y Categorías, Guardar se habilita solo con cambios y pide confirmación.
- Los títulos bajan, la luz es la de la Agenda y cada icono tiene su color.

### Rendimiento

- Solo se anima la sección a la vista. Se quitaron los ejemplos que rotaban en la barra y el desenfoque permanente del menú.

### Sincronización

- **Causa encontrada:** el registro diario enviaba `restMinutes`, que las reglas no aceptan; Firestore rechazaba el documento y la cola se detenía. Ya no se envía: los descansos quedan en el dispositivo.
- Un documento rechazado ya no detiene a los demás y se reintenta.
- No se tocaron las reglas ni las cuentas.

### Orden del proyecto

- Carpetas y archivos en español, con pantallas separadas de componentes. Los archivos que mezclaban temas se dividieron; `controlador_de_la_app.dart` y `conversacion.dart` siguen enteros porque tratan un solo tema.
- Se borraron código y dependencias sin uso (`intl`, `cupertino_icons`, la insignia y sus explicaciones) y las imágenes de referencia. El anteproyecto pasó a `docs/anteproyecto.pdf`.

## Reporte: rutinas, semana y mes, el repaso del artifact y eliminar la cuenta (23-nov-2026)

**Qué se hizo.**

- Se rediseñó lo que había quedado pendiente: las rutinas y la Agenda en semana.
- Se repasó el artifact sección por sección contra la app, comparando capturas, y se corrigió lo que no coincidía.
- Se agregó «Eliminar cuenta».

La suite queda en verde (438 pruebas).

### Agenda (`s07_agenda/`)

- **Mes (AG1):**
  - cada actividad muestra la hora y hasta dos líneas del título; la semana crece hasta el doble y, si no cabe todo, primero se ocultan las rutinas y luego dice «+N»;
  - el color es el de la categoría y las tareas llevan su bolita a la derecha; lo atrasado (desde el día siguiente) lleva la hora sobre naranja, igual en claro y en oscuro;
  - en la semana: la hora (con «!» si está atrasada), el icono de su tipo (calendario o ✓) y el título; la bolita marca la tarea;
  - en oscuro, la luz de la Agenda se carga hacia el título y se extiende a los lados;
  - en modo claro, la luz es plena en el título y se desvanece poco a poco detrás de los controles, que son blancos.
- **Degradados (VS4):** ahora son continuos. En claro cambiaban de pendiente de golpe a media pantalla y en oscuro el resplandor se recortaba contra su borde.
- **Semana (AG2):** cada actividad en una línea con la raya de su color. Hoy va en una tarjeta blanca y flotante; los días pasados, tenues; los días vacíos dicen «Libre».
- **El «+» (AG2–AG5):** en la Agenda la barra ya no se ve. El «+» de la semana y del día la abre, y tocar un espacio del día la abre con esa hora. Al terminar, se esconde. En el mes se toca un día.

### Menú inferior y colores

- **Menú (`navegacion.dart`):** una píldora recta de vidrio que flota; el contenido pasa por detrás. Moody es la esfera con la hoja, quieta y sin fondo. Al presionar un destino se enciende un brillo; el indicador se desliza y la página que llega crece y aparece. La luz de abajo toma el color de la sección.
- **Colores de categoría (`category_style.dart`):** turquesa, azul, lavanda, verde, malva, lima, índigo y pizarra, para acompañar al azul y al verde de la app. El naranja y el rojo quedan para los avisos. Quien tenía un color anterior ve su reemplazo, sin tocar lo guardado.

### Rutinas (C&A4) y preferencias

- Un grupo blanco con una fila por rutina: el icono según el nombre (🍽 Almuerzo, 🚌 Transporte…), el nombre, «L–V 12–13» y ›. Abajo, «Agregar rutina».
- Categorías, Sueño, Franjas y Rutinas usan el encabezado del artifact: ‹ y el título grande sobre la luz azul.

### Eliminar la cuenta (C&A10, `s10_cuenta/eliminar_cuenta.dart`)

- Está al final de Cuenta y ajustes, aparte y en rojo.
- Antes de borrar, dice con tus cifras todo lo que se pierde:
  - las actividades;
  - el progreso, la racha y los logros;
  - las preferencias;
  - lo que Moody aprendió de ti;
  - la cuenta misma.
- Ofrece «Cerrar sesión» en su lugar, por si solo quieres un descanso.
- Solo borra con la contraseña y la casilla «Entiendo que se borra todo y que no se puede recuperar». El botón rojo es el único de la app.
- **Qué borra y en qué orden:**
  1. confirma la contraseña con Firebase;
  2. pausa la sincronización;
  3. borra en Firestore las tareas, los registros diarios y el perfil;
  4. borra el usuario de Firebase Authentication;
  5. borra todo lo de esa cuenta en el teléfono y cancela sus avisos.

  Si la contraseña es incorrecta o no hay conexión al empezar, no se borra nada. Si falla a mitad del paso 3 o en el 4, la cuenta sigue activa, pero parte de la nube puede haberse borrado ya; la app lo dice y se puede reintentar.
- **Sin cuenta:** dice «Borrar mis datos» y borra solo lo de este teléfono. Otras cuentas del mismo teléfono no se tocan.
- Las reglas de Firestore ya permitían que cada persona borrara lo suyo; no se cambiaron ni se volvieron a desplegar.

### El repaso del artifact

Se capturó cada galería del artifact y se comparó con las capturas de la app:

- Se miraron todas las secciones; las que tienen muchos estados (avisos, tarjetas PM y RE) se compararon también por sus textos y acciones en el código.
- Se corrigió lo que no coincidía:
  - **Horas:** en toda la app ahora van sin cero inicial («9:00», no «09:00»), como en el artifact.
  - **Opciones de las sesiones:** el dato de cada una («sábado 21», «hasta el domingo») va a la derecha.
  - **Prioridades (PM3):** ahora tiene barras: el puesto, el nombre y el tiempo dedicado.
  - **Cuenta y ajustes (C&A1):** el encabezado «‹ Tu cuenta», grupos blancos y flotantes en modo claro (ya no grises) y etiquetas en versalitas.

Segunda parte del repaso:

- **Menú:** está siempre, también en las listas y en las sesiones con Moody. En una sesión que pide confirmar, el primer toque enciende «¿Salir? Sí».
- **Atrasadas (AT1, AT4):** con varias, una lista que se resuelve una por una (`s06_marcar/atrasadas.dart`).
- **Reprogramar:** P1 con botones abajo, P2 empieza con una recomendación y P3 dice la razón de cada opción.
- **Evento libre (EV1):** el mini día en dos filas.
- **Avisos:** AV4 abre la recomendación para aceptarla o mantener la hora; AV5 dice el tiempo libre.
- **«Ver qué hacer» (RE1–RE6):** sus textos con cifras y todas sus salidas (mover a tu franja, separar los cruces, apagar el recordatorio, recordar la duración).
- **Notificaciones (N1):** una página, con aro en lo importante.
- **Artifact:** C&A7 dice lo que hace la app (un enlace al correo).

### Corregido de paso

Al cerrar sesión o eliminar la cuenta, las páginas que se cerraban animadas perdían su controlador y fallaban. Ahora el controlador anterior se conserva hasta que empieza la sesión siguiente, y cada sesión nueva crea uno propio, así los datos nunca se mezclan.

## Reporte: todo el artifact en la app (22-nov-2026)

**Qué se hizo.** Se pasó a la app todo lo que faltaba del artifact, en el orden pedido:

1. el algoritmo;
2. Agenda y Listas;
3. Cuenta y ajustes;
4. Progreso;
5. Notificaciones.

Además, se diseñó la entrada (bienvenida, cuenta, configuración inicial y tutorial), primero en el artifact (sección 13) y luego en el código. La suite completa queda en verde (430 pruebas).

### 1 · Algoritmo

- **Todo usa la nota por pilares** (`algorithm/pillar_rules.dart`):
  - el espacio que queda libre al reprogramar (P3, P3b);
  - poca energía (EN1, EN2);
  - la mejor hora (AV4).

  El algoritmo anterior ya no decide nada de esto.
- **Marcar a tiempo:**
  - **marcada tarde:** cuando se marca más de 1 h después del fin, o al día siguiente si no tenía hora;
  - **recordatorio temporal:** se activa con 30 % o más de olvidos en 14 días y se apaga con 85 % a tiempo en 7.
- **Avisos antes:** hasta 2, en «Ninguno» por defecto. Si se olvidan 2 eventos en 14 días, Moody ofrece uno 30 min antes.
- **Sueño (AV6):** con 3 o más planificaciones en horas de sueño en 14 días, el reposo pregunta si cambiaron las horas de dormir.
- **Prioridades:** son un orden que se arrastra, no porcentajes.
- El detalle está en `docs/ALGORITMO.md` §3.8, §3.9 y §3.12.

### 2 · Agenda y Listas (`s08_listas/`)

- **Notas (LIS3)** reúne todo lo que no tiene fecha (notas, y tareas o eventos sin día), con su tipo y su categoría. Si hoy queda tiempo libre, propone planificar una.
- **Cada categoría (LIS2)** es una lista con la luz de su color, filtros (Pendientes, Completadas, Todas) y grupos (Atrasadas, Próximas, Notas). Abajo enlaza a lo que Moody sabe de ella.
- **Listas rápidas y vacías (LIS4):** usan la página del artifact. ‹ y el título quedan fijos arriba.

### 3 · Cuenta y ajustes (`s10_cuenta/`)

- **Categorías y prioridades (C&A2, C&A2b):** se ordenan arrastrando. Una hoja permite crear o editar el nombre, el icono y el color, o quitar una categoría (mínimo 3).
- **Sueño (C&A3):** los márgenes grandes y centrados. Si viene del aviso, dice lo que Moody notó.
- **Notificaciones (C&A5):**
  - el recordatorio para marcar, con «Temporal»;
  - el 1.º y el 2.º aviso antes;
  - los avisos importantes y las ideas de Moody.
- **¿Cómo funciona Moody? (C&A8, C&A8b):** una sección por cada parte de la app, con su regla resaltada. «¿Cómo decido?» lleva a la sección de su paso, y el recorrido animado sigue en «Verlo paso a paso».

### Entrada y primeros pasos (sección 13 del artifact)

- **Bienvenida (E0):** la esfera, «Hola, soy Moody» y tres salidas: crear cuenta, ya tengo cuenta y probar sin cuenta.
- **Crear cuenta, iniciar sesión y restablecer la contraseña (E1–E3b):** son pantallas completas, ya no ventanas.
  - Cada error se dice junto a su campo, en palabras y con su salida. Por ejemplo: «Ese correo ya tiene una cuenta · Iniciar sesión con él».
  - Las reglas de la contraseña (8 caracteres o más, una letra y un número) se marcan mientras se escribe, y se puede ver la contraseña.
  - Los errores que no son de un campo (sin conexión, demasiados intentos, credenciales incorrectas) van en un aviso arriba del botón, con qué hacer.
  - La contraseña nunca se guarda: va directo a Firebase.
- **Configuración inicial (Q1–Q5):** Moody pregunta una cosa por pantalla, con «1 de 5»:
  - el nombre;
  - las prioridades por orden;
  - el sueño;
  - las franjas;
  - las rutinas.
- **Tutorial (C&A9):** cinco pasos con la esfera explicando cada parte. Se puede saltar.

### 4 · Progreso (`s09_progreso/`, `algorithm/progress_modules.dart`)

- **«Lo que encontré»** muestra los módulos PM1–PM9, calculados con datos reales:
  - horarios tuyos frente a los de Moody;
  - franjas;
  - prioridades;
  - lo que se mueve;
  - varias a la vez;
  - sueño;
  - marcar a tiempo;
  - duraciones;
  - el registro.

  Cada uno felicita o lleva a «Ver qué hacer» (RE1–RE6), que son sesiones moradas con la acción sugerida.
- **Sin datos (PR3):** con menos de 7 días o 10 actividades resueltas, dice cuánto falta, con barras.
- **Indicadores (PI1–PI3):** cada página tiene la luz de su color. La de calidad dice cómo se calcula («11 de 14 = 79 %») y los niveles.
- **Franjas (PR4):** al cambiarlas, se resalta la que sugieren los datos.

### 5 · Notificaciones

- **Panel (N1):** dos secciones, cada una con «Marcar como leídas».
  - **Por hacer:** lo atrasado, lo que sigue sin marcar, lo próximo y los avisos que llegaron. Se limpia sola.
  - **Ideas de Moody:** los hallazgos y los logros.
- **Tareas sin hora (N2, N3):** avisan a la hora de despertar. Si en un día hay más de 3, llegan en una sola notificación: «Tienes N tareas para hoy».
- **Idea de la semana:** los domingos a las 19:00. Se apaga con «Ideas de Moody».

### Por confirmar en el teléfono

- Las notificaciones con la app cerrada (el arreglo del icono es del reporte anterior).
- La hora de despertar de las tareas sin hora.
- Arrastrar para ordenar las categorías.

## Reporte: el código ordenado como el artifact y las proporciones del artifact (22-nov-2026)

**Qué se hizo.** El código de la interfaz se reorganizó por las secciones del artifact (`docs/propuesta_rediseno.html`) y cada pantalla se rehízo con sus proporciones, en el orden del artifact. La suite completa queda en verde (412 pruebas). Se revisó con capturas en claro, en oscuro y en un teléfono pequeño (`SHOTS_SMALL=1`).

### Dónde está cada cosa

- **La interfaz** vive en `lib/pantallas/`, una carpeta por sección del artifact:
  - `s00_lenguaje_visual`;
  - `s01_reposo`;
  - `s02_escribir`;
  - `s03_planificar`;
  - `s06_marcar`;
  - `s07_agenda`;
  - `s08_listas`;
  - `s09_progreso`;
  - `s10_cuenta`;
  - `s11_notificaciones`;
  - `s12_identidad`.

  Los eventos (4) y reprogramar (5) usan la conversación de `s03_planificar` y `flujos.dart`.
- **Buscar una pantalla:** `lib/pantallas/MAPA.md` dice en qué archivo está cada código (OR3, H1, AV2, C&A5…). Cada archivo nombra también sus códigos en el encabezado.
- **La lógica** sigue aparte: `algorithm/`, `models/`, `services/`, `state/` y `sync/`.

### Proporciones del artifact (`s00_lenguaje_visual/escala.dart`)

- **Cómo se calcula:**
  - En el artifact, cada teléfono es una pantalla de 256 × 554 px.
  - Cada medida del artifact se multiplica por la escala de la pantalla real (`context.px(n)`).
  - En un teléfono de 390 × 844 la escala es 1,52.
  - En un teléfono bajo manda el alto, así que todo se achica un poco y nada se amontona.
  - El límite es 1,8, para tabletas.
- **Resultado:**
  - la esfera, las preguntas y el titular del reposo son grandes, como en el artifact (la pregunta, en dos líneas);
  - la franja de color baja hasta donde la pone el artifact: 46 % en las sesiones y 58 % en el reposo;
  - los botones van abajo, junto al pulgar;
  - si la letra del teléfono es grande, la pregunta se desplaza junto con las opciones y los botones no se mueven.
- **Superficies** (`superficie.dart`): en oscuro, como en el artifact. En claro, las tarjetas y los avisos son blancos y flotan; el gris del artifact se cambió por blanco. El artifact también se actualizó con este cambio.

### Lo que cambió por sección

- **0 · Lenguaje visual:**
  - el encabezado, el anillo de energía, la navegación y la sesión (‹, la esfera y ✕) con las medidas del artifact;
  - botones nuevos del artifact (`MoodyButton`): principal, secundario, recomendado y enlace.
- **1 · Reposo:**
  - esfera de 72, titular de 21 y «Ver» de cristal;
  - las referencias («Reunión de proyecto») van en una sola línea;
  - los avisos son blancos y flotan en claro.
- **2 · La barra (C0–C5):**
  - una sola burbuja con el día ✕, la hora ✕ y la duración;
  - debajo, solo los iconos, centrados;
  - el selector aparece donde estaban los iconos y se cierra con «Listo»;
  - el botón del tipo es de su color y la flecha ↑ envía.
- **3 · Planificar:**
  - los botones van abajo;
  - U1 ya no tiene minicalendario: «Elegir y poner la hora» está dentro de la tarjeta elegida (U1b);
  - V3–V5 muestran sus salidas como botones, primero la recomendada con su regla;
  - H1 tiene las ruedas del artifact;
  - «Ver por qué» (CD1, CD2) es una sesión morada.
- **6 · Marcar:** la hoja de completar (AG6) y «Listo» (L1) con las medidas del artifact.
- **7 a 11:** las letras se adaptan a la pantalla y los títulos tienen el tamaño del artifact.
- **10 · Cuenta y ajustes (C&A1):**
  - la cuenta va en una tarjeta;
  - después, Preferencias (categorías, sueño, franjas, rutinas, apariencia, sonidos) y Más;
  - Apariencia se abre en una ventana;
  - la contraseña se cambia con un enlace al correo, así que nunca pasa por la app.

### El mapa del artifact, corregido

- **El mapa completo:**
  - cada aviso lleva a su sitio (AV1 → AT, AV2 → MK, AV3 → EN, AV4 → H1, AV5 → Notas, AV6 → Sueño, AV7 → Agenda);
  - reprogramar un evento pasa por EV2 y EV3;
  - las notificaciones llevan al detalle o a «Ver qué hacer».
- **Planificar:**
  - «Elegir día» lejano va a F1;
  - D2 y D3 tienen sus salidas;
  - U4 lleva a H1;
  - U5 aparece cuando un día no tiene espacio;
  - V5 permite «Buscar otro momento».

### Notificaciones con la app cerrada

- **La causa:** desde que el icono de la app es adaptable, el aviso usaba ese icono. Android no lo acepta como icono pequeño de una notificación.
- **El arreglo:** las notificaciones tienen su propio icono, la esfera de MoodyDo en blanco sobre transparente. El icono grande es la esfera a color.
- **En la versión release:** los iconos no se borran al reducir recursos (`res/raw/keep.xml`). R8 tampoco toca el receptor de alarmas (`android/app/proguard-rules.pro`).
- **Por confirmar:** que lleguen con la app cerrada se confirma en el teléfono.

### Icono de la app

El fondo era grisáceo porque el halo azul difuminado de la esfera cubría todo el icono. Ahora, en claro, el icono va sobre blanco puro, sin halo. Lo genera `tool/make_icon.py`.

### Dónde suena cada sonido (`s12_identidad/sonidos.dart`)

| Sonido | Cuándo |
| --- | --- |
| `complete` | Al tocar Completar o Asistí, y al responder «Sí, la hice» a una atrasada |
| `confirm` | Al guardar una actividad con tu propia hora |
| `accept` | Al guardar el lugar que recomendó Moody |
| `notice` | Cuando Moody pregunta por poca energía (EN1) |
| `streak` | Al ganar un logro o subir la racha |

Se apagan en Cuenta y ajustes › Sonidos.

### Código retirado

- `algorithm/day_summary.dart` y su prueba.
- Las tarjetas del plan antiguo y las filas de la línea del día.
- «¿Cómo amaneciste?» en ventana: R1 va en el reposo.
- El minicalendario de la conversación.
- Otras piezas que ya no se usaban.

### Lo que faltaba del artifact (hecho en el reporte siguiente)

- **Agenda y listas:**
  - la semana y el mes al detalle;
  - la luz de cada categoría (LIS2);
  - Notas y «Sin fecha» como una sola lista (LIS3).
- **Cuenta y ajustes:**
  - categorías por prioridad arrastrando (C&A2, C&A2b);
  - Sueño con los campos grandes (C&A3);
  - Notificaciones con el recordatorio temporal y los avisos antes (C&A5);
  - «¿Cómo funciona Moody?» por secciones (C&A8);
  - el tutorial reescrito (C&A9).
- **Progreso:**
  - las páginas de cada módulo y «Ver qué hacer» (PM, RE);
  - las páginas PI con su nuevo diseño.
- **Notificaciones:** el panel con «Por hacer» e «Ideas de Moody» (N1) y el aviso agrupado (N3).
- **Algoritmo:** el espacio liberado (P3) y la replanificación todavía usan el algoritmo anterior (`PlanAdvisor`). Pasarlos a la nota por pilares es un cambio del algoritmo y va aparte.

## Reporte del rediseño: propuesta de diseño, versión 8 (22-nov-2026)

**Qué se hizo.** Se llevó a la app la propuesta de diseño aprobada (`docs/propuesta_rediseno.html`). Se hizo por fases, con un commit por fase y la suite completa en verde en cada una (415 pruebas). Las pantallas se revisaron con capturas en tema claro y oscuro (`tool/shots/shots_test.dart`).

### Base visual

- **La luz** (`light_stage.dart`):
  - una franja de color arriba, que en oscuro es un resplandor;
  - al escribir, una luz que sube desde abajo en todo el ancho, con el color del tipo (verde tarea, azul evento, morado nota);
  - los colores cambian en 0,8 s.
- **La esfera de Moody** (`moody_orb.dart`): partículas que giran en 3D alrededor de una hoja. Tiene 8 estados: reposo, escuchando, pensando, preguntando, alerta, listo, explicando y energía. Se detiene con «reducir movimiento».
- **Encabezado:**
  - a la izquierda, la energía (el número dentro del anillo, sin rayo) y la racha (una llama que brilla);
  - en el centro, solo el título;
  - a la derecha, la campana y el perfil, que abre «Cuenta y ajustes».
- **Navegación:** flotante, con Agenda, Moody y Progreso.

### Identidad

- **Nombre:** la app se instala como **MoodyDo**.
- **Icono:** un recorte de la esfera azul, adaptable, sobre blanco en tema claro y sobre negro en oscuro (`values-night`); también trae una versión monocroma. Lo genera `tool/make_icon.py`.
- **Sonidos:** son synthwave suaves y los genera `tool/make_sounds.py`. «Completar» lleva un poco del acorde de la racha. «Racha y logros» es nuevo: dura unos 6 s y se abre por capas.

### Moody en reposo (`home_screen.dart`)

- **El saludo** sale cada vez que se abre la app y dura 10 s:
  - buenos días desde las 3:00;
  - buenas tardes desde las 12:00;
  - buenas noches desde las 19:00.
- **El texto grande** sigue un orden fijo y cambia con una rueda:
  - ahora tienes;
  - hoy tienes N cosas;
  - a las HH tienes;
  - hoy te queda;
  - te quedó sin marcar;
  - completaste todo;
  - hoy no tienes nada.
- **«Ver»** abre ese día en la Agenda y resalta la actividad, o en ámbar lo que quedó sin marcar.
- **Los avisos** van abajo, cerca del pulgar, en un carrusel:
  - atrasadas;
  - márcala a tiempo, con los minutos que quedan;
  - sigue sin marcar;
  - poca energía;
  - mejor lugar, para una tarea a la que le pusiste la hora («Mantener» no vuelve a preguntar);
  - notas;
  - mañana.
- **Primera apertura del día:** «¿Qué tal dormiste?» va dentro del reposo y la barra queda bloqueada hasta responder. Después, «Hoy empiezas con X % de energía» rueda a «¡Dale con toda!».

### Agenda y Listas

- **La Agenda** tiene Mes y Semana, «Hoy», que abre el día, y «Listas». La semana es nueva.
- **Listas** (`lists_screen.dart`) reúne:
  - lo que queda por resolver;
  - todas las actividades;
  - Notas («cosas sin fecha»);
  - las importantes;
  - las reprogramadas;
  - cada categoría.
- **Los accesos rápidos** del Home anterior viven ahora en Listas.

### La barra

- **Primero se elige el tipo:** aparecen tres botones pegados a la barra y nada viene elegido. Después, el tipo queda a la izquierda, como antes.
- **La importancia** ya no viene en «Media».
- **Horas sueltas de 1 a 5** («de 3 a 4», «a las 5») sin mañana ni tarde se entienden de la tarde.
- **Errores corregidos:**
  - al elegir el tipo se cerraba el teclado, porque el campo cambiaba de posición en la fila;
  - el detalle decía «Atrasada» a lo que había terminado hacía minutos; ahora dice «Sin marcar», y atrasada es desde el día siguiente.

### Algoritmo

- **La nota de 0 a 10 por pilares** (`pillar_scorer.dart`) ordena los lugares que se proponen y compara la hora elegida con el mejor lugar del día. La tabla, los rangos de energía, por qué vale lo que vale cada pilar y por qué la satisfacción entra por la energía están en `docs/ALGORITMO.md` §3.4.
- **Umbral y empates:** otra opción se recomienda solo si es 1 punto mejor; si dos empatan, gana la más temprana.
- **Los cruces** (`adviseConflict`): se revisan cinco reglas en orden y la primera que se cumple marca la salida recomendada:
  - otro momento;
  - mover lo otro;
  - las dos a la vez;
  - guardar igual.

  La sesión dice qué regla fue.
- **Registros:** se conservan 60 días en lugar de 30, para comparar 30 días con los 30 anteriores.

### Sesiones con Moody (`session_scaffold.dart`, `why_sheet.dart`)

- **Pantalla completa:**
  - arriba, ‹, la esfera y ✕, que pide «¿Salir? Sí»;
  - la pregunta sobre la franja;
  - las opciones apiladas;
  - al fondo, la tarjeta de la actividad, con su hora y los tres iconos en una línea.
- **Cada lugar** lleva su nota y su calificación: mejor opción, posible o menos conveniente. La recomendada dice «Te recomiendo esta · Ver por qué».
- **«Ver por qué»** muestra la suma pilar por pilar. Al tocar otra opción, se ve cuánto le falta frente a la recomendada en cada pilar.
- **«¿Cómo decido?»** es pequeño y lo explica en palabras.

### Progreso (`profile_screen.dart`, `progress_parts.dart`)

- **Arriba,** la calidad, con su carita y su veredicto.
- **Abajo,** la racha y el cumplimiento, de la semana o de 30 días: la palabra en grande, la cifra pequeña y el brillo con partículas.
- **«Lo que encontré»** muestra lo que conviene mejorar, y una tarjeta de logros felicita.
- **La cuenta** (nombre, sincronizar, cerrar sesión) pasó a «Cuenta y ajustes».

### Explicación y notificaciones

- **«¿Cómo funciona?»** explica la nota de 0 a 10 y suma páginas para los cruces, reprogramar, las atrasadas y la poca energía.
- **El recordatorio** lleva solo el título y su hora de inicio y fin, y avisa a la hora. Ya no avisa 10 min antes ni pone «Tarea:».

### Lo que falta de la propuesta

Estas partes no se llevaron todavía a la app:

- **Marcar:**
  - el aviso de sueño (AV6);
  - el recordatorio temporal para marcar;
  - «marcada tarde» con la hora aproximada en ruedas.
- **Eventos y notas:**
  - el motivo de «No asistí»;
  - juntar Notas y «Sin fecha» en el modelo de datos.
- **Ajustes:**
  - las prioridades por orden en lugar de porcentajes;
  - los avisos antes, elegibles en los ajustes;
  - Apariencia en una ventana.
- **Progreso:** las páginas de cada módulo y recomendación (PM y RE).
- **Otros:**
  - la burbuja única con día, hora y duración en la barra;
  - el tutorial reescrito.

`algorithm/day_summary.dart` ya no se usa en la interfaz: el reposo calcula su propio texto. Se conserva porque tiene pruebas.


## Reporte: el algoritmo como secretaria, la energía con reglas fijas y los últimos ajustes (13-nov-2026)

**Por qué se hizo.** Al probar la app aparecieron tres problemas de fondo:

- **Las horas exactas no convencían.** El algoritmo proponía 9:15 o 10:00, que casi nunca coincidían con lo que la persona quería, y mostraba tres opciones de golpe con mucho texto.
- **La conversación no ocurría.** Debía comportarse como una secretaria: mirar la agenda, preguntar lo justo y recomendar **dónde**.
- **Los puntajes salían casi iguales.** Se revisó `slot_scorer.dart`: no era un error de cálculo. Prioridad, satisfacción y urgencia son de la tarea (la urgencia se mide desde *ahora*), valen lo mismo en todos los horarios y suman la mitad del peso; la energía quedaba neutra sin la dificultad elegida. Entre las 9:00 y las 9:15 solo cambiaban la hora deseada, las preferencias y un poco el equilibrio.

### Algoritmo

| Qué | Antes | Ahora |
| --- | --- | --- |
| Qué recomienda | Una hora exacta | **Dónde:** día, jornada (mañana, tarde, noche) y posición («antes del Gimnasio», «entre X y Y»). La persona marca la hora con una rueda (`placement_advisor.dart`) |
| Qué se compara | Inicios de 15 en 15 minutos | **Ventanas:** cada hueco libre de una jornada, puntuado en su punto medio. Los criterios que valen igual en todas se agrupan en una línea («iguales en todas las opciones») |
| Orden de los pilares | Implícito en los pesos | Explícito: disponibilidad → importancia → fecha y margen → jornada pedida → franjas y energía → vecinos → carga del día → historial. Ver `docs/ALGORITMO.md` |
| Eventos | Tres horarios | Revisa el rango. Libre: «Está libre» con contexto. Se cruza: guardar igual, mover una de ellas (cuál y a qué día) u otro momento (día y jornada) |
| Tareas | Tres horarios o «Guardar así» | Sin día: Hoy, Mañana, Esta semana, Elegir día o Sin fecha. Hoy o mañana sin hora: pregunta la jornada (solo las que quedan). Día lejano: «¿antes o después?» (reemplaza el botón «se mueve») |
| Horas ambiguas | «a las 9» ya se resolvía | También los rangos: «de 6 a 11» escrito a las 3:00 p. m. es de 18:00 a 23:00 |
| Obligatorios | Categoría, prioridad y satisfacción siempre | Importancia siempre (empieza en media). Categoría y satisfacción si es alta o media (satisfacción no en «Deberes personales»). Los eventos piden todo |
| Energía de la actividad | Se elegía al crear (círculo) | **No se pregunta.** El gasto esperado sale del historial de la categoría (3 o más) o del gasto base del tipo |
| Reprogramar | Panel de opciones | La misma conversación; nunca propone el lugar donde ya estaba |

### Energía con reglas fijas (`energy_curve.dart`)

| Qué | Antes | Ahora |
| --- | --- | --- |
| Punto de partida | Lo reportado o una referencia por el sueño | «¿Cómo amaneciste?» con tres caritas: 100, 85 o 70 %. Sin respuesta, 100 % |
| Durante el día | −2 por hora, +4 en franja productiva, «¿Cómo te sientes?» | Baja en línea recta hasta 5 % a la hora de dormir; en las franjas productivas (**modo Focus**) a la mitad. No se pregunta |
| Al completar | Bien +5, igual 0, cansado −10 | Tarea −3 %; evento −6 % −2 %/h (máx. −16 %); por la carita: ×1, ×1,25, ×1,5 |
| Descansos | Recuperación aprendida | +8 % cada 30 min, hasta +16 % al día |
| Sueño | Una hora de acostarse y otra de levantarse | Márgenes («entre 22:30 y 23:30»), en la configuración y en preferencias |
| Panel | Valor, «¿Cómo te sientes?», «Ajustar exacto» | Informativo: curva del día con las franjas Focus, cuánto baja por hora (normal y Focus), lo gastado hoy, las reglas y los descansos |
| Energía baja | Pregunta «¿Cómo te sientes?» | Cerca de dormir (3 h o menos), con energía baja y pendientes: «¿Movemos algo para mañana y descansas?», una vez al día |
| Colores | Verde, amarillo, rojo | Escala continua: azul → verde (65 %) → café anaranjado (35 %) → rojo cerca del 15 % |
| Palabras | Solo porcentajes | Primero la palabra y el porcentaje entre paréntesis: energía alta, buena, media, baja, muy baja; gasto leve, moderado, alto, muy alto |

### Interfaz

| Qué | Antes | Ahora |
| --- | --- | --- |
| Completar | La tarjeta se transformaba | Vuelve la ventana: tres caritas que flotan (superfeliz, normal, aburrida), rueda del tiempo real desde «No sé» y, abajo a la derecha, «Terminada ⚡ Gasto moderado» (sin porcentaje). El gasto vuela hasta el anillo de energía, que crece, brilla y baja |
| Barra | Ejemplos en varias líneas, fila de etiquetas, círculo de energía | Ejemplos en una línea; mientras está activa el fondo se desenfoca y la barra brilla; la píldora de fecha muestra el rango («Hoy 18:00–23:00») y su X borra valor y texto |
| Detalle | «Tarea» arriba, fecha bajo el título, botones lado a lado | Tipo pequeño sobre el título con lápiz, sin línea de fecha, origen como indicador pequeño, Completar arriba y Reprogramar debajo, eliminar junto a la X |
| Home | Barra de energía, aros que giran, insignias junto a la hoja | Anillo de energía en el encabezado junto a la racha; «1 de 3 hechas» como línea de avance; luces azules y verdes que se mueven; la hoja se transforma en el icono de lo que dice; hasta dos globos (uno pasajero y uno fijo con X); título «Hoy»; «Pendientes» pasa a «Sin fecha» |
| Tarjeta | Hora arriba, nombre de la categoría | Título destacado; una fila con la hora en un chip, bandera, icono de categoría y carita |
| Calendario | Líneas verticales en el mes | Sin ellas |
| Perfil | Tarjetas de indicadores, gráficas a la vista, hojas deslizantes | «Moody dice» con lo más fuerte del algoritmo; indicadores que flotan (la racha activa brilla como una llama); gráficas plegadas en «Ver detalles»; cada indicador abre una página completa |

### Errores corregidos

- **Un evento perdía su hora al guardarse** desde la conversación.
- **Reprogramar volvía a proponer el mismo lugar.**
- **El rechazo de lo propuesto no quedaba en la memoria** al cerrar la conversación.
- **Lo gastado hoy** contaba solo lo agendado hoy; ahora cuenta lo completado hoy.
- **La curva de energía** saltaba a 100 % si la hora de dormir era medianoche.

### Código retirado

`recommendation_panel.dart` (reemplazado por `plan_conversation.dart`), la completación dentro de la tarjeta (`InlineCompletion`), el diálogo «¿Cómo te sientes?» y sus ajustes (`FeelChoice`, `kFeelings`, `showLowEnergyDialog`), `reportEnergy` y el aprendizaje de la recuperación por reporte, el círculo de energía al crear y `_EnergyBar` del Home.

## Reporte de la planificación conversacional

**Por qué se hizo.** El núcleo del trabajo de grado es el algoritmo, y el panel de planificación no lo mostraba bien: tres opciones casi iguales («Conveniente por prioridad alta») y un campo de texto para pedir otra hora. Esta ronda pone el foco en que el algoritmo **explique con datos reales y comprobables** por qué recomienda algo, y en marcar dentro de la app qué es del algoritmo.

### Algoritmo y planificación

| Qué | Antes | Ahora |
| --- | --- | --- |
| Explicación de cada opción | «Conveniente por prioridad alta…» en todas | `PlanExplainer` arma hechos con datos reales: lo de antes y después, lo importante primero, energía, franja, historial por franja, reprogramaciones, carga del día y del siguiente, límite y equilibrio. La recomendada se resalta; las demás dicen en qué se diferencian |
| Elegir una opción peor | Se guardaba sin más | Si tiene 10 puntos o más menos que la mejor, se muestra en qué pierde y se confirma con «Elegir de todas formas» |
| Panel | Lista de opciones y textos | Conversación: la hoja piensa con su gesto, «Está libre. ¿Lo confirmo?» con la tarjeta tal como quedará, «Cambiar hora», «Ver por qué» con hechos, puntaje y una línea del día animada |
| Pedir otra hora | Campo de texto «mañana a las 5» | «Prefiero otro día»: un mes compacto con la carga de cada día. MoodyDo opina sobre ese día y propone ese o los de al lado (`evaluateAround`) |
| Origen del horario | Solo una razón opcional | El detalle dice «Lo recomendó MoodyDo» con su porqué, o «Lo elegiste tú» y lo que MoodyDo propondría si es claramente mejor |
| Reprogramar | Volvía a proponer el mismo horario | Empieza en las opciones y no repite el horario actual |
| Reagendar una atrasada | Cambiaba el estado antes de elegir | **Corregido:** nada cambia hasta elegir horario; si se cierra, vuelve la pregunta |

### Transparencia

- **Insignia «Moody»** en lo propio del algoritmo. Al tocarla explica qué hace, la regla con los números reales del código y cómo comprobarlo.
- **«¿Cómo funcionas?»** (Perfil y Ajustes): presentación animada con:
  - qué busca;
  - qué tipo de algoritmo es frente a otros y por qué se escogió;
  - su árbol de flujo y qué funciones comparten datos;
  - las restricciones;
  - la fórmula con los pesos reales y un ejemplo numérico;
  - qué aprende;
  - tres ejercicios para probarlo.
- **Calidad de planificación en palabras** (Muy bien, Bien, Mejorable, Regular, No muy bien). Al abrirla, primero un resumen con el porcentaje y lo que más cuesta; las listas quedan plegadas.

### Interfaz

| Qué | Ahora |
| --- | --- |
| Barra | El tipo vuelve al botón de la izquierda y abre una píldora pequeña. Los círculos muestran solo el icono en su color (fecha, hora y duración, con texto). Las opciones van en una fila desplazable. Primero la energía y luego la duración, que se elige con una rueda y se borra con una X |
| Completar | La tarjeta se transforma: tres opciones de cómo te sientes y el tiempo real («No sé», de 5 en 5 hasta 1 h y luego en horas hasta 15). Si la tarjeta no está a la vista, aparece la ventana |
| Detalle | Mismo aspecto que la barra, centrado. «Guardar» y «Deshacer cambios» solo aparecen si hay cambios. Sin botones de ir al inicio o al calendario |
| Home | La hoja habla en globos a sus lados (saludo, felicitación, atrasos, energía baja) con un gesto. El resumen va centrado y su brillo respira. La línea del día tiene un punto por actividad, la hora dentro de la tarjeta y huecos mínimos («42 min libres») |
| Calendario | El día es más compacto (42 px por hora). Para crear se mantiene presionado |
| Perfil | Centrado: avatar con sincronizar a su lado, nombre, correo, estado pequeño y cerrar sesión. Los indicadores tienen brillo, y la racha es dorada y crece si está activa |
| Racha | El botón abre la página. Cada logro explica cómo conseguirlo |
| Modo oscuro | Las tarjetas ya no tienen contorno |

### Errores corregidos

- **Reagendar una atrasada** cambiaba su estado antes de elegir horario.
- **El resumen del Home** no se actualizaba al pasar a formato de 12 horas.
- **Al reprogramar** se volvía a proponer el mismo horario.

### Código retirado

`TaskFieldsEditor` y sus piezas (`_CategoryRow`, `_FieldTile`, `_SatisfactionOption`, `showOptionsDialog`), el campo de texto y la etapa de duración del panel, los accesos «Ir al inicio» y «Ver en calendario», `suggestedDurationFor`, y el aviso de energía baja, que ahora lo dice la hoja.

## Qué es del algoritmo y qué es complemento

El proyecto es el algoritmo. La app es la forma de usarlo. En la interfaz, lo propio del algoritmo lleva la insignia «Moody».

| Fundamental (algoritmo) | Dónde vive | Complemento | Dónde vive |
| --- | --- | --- | --- |
| Restricciones duras | `algorithm/available_slot_generator.dart` | Intérprete de texto | `services/input_interpreter_service.dart` |
| Puntuación ponderada | `algorithm/slot_scorer.dart` | Notificaciones | `services/notification_service.dart` |
| Asesor y opciones alrededor de un día | `algorithm/plan_advisor.dart` | Racha y logros | `algorithm/streak_calculator.dart` |
| Explicaciones con datos | `algorithm/plan_explainer.dart` | Sincronización | `sync/` |
| Memoria por categoría | `algorithm/category_memory.dart` | Interfaz, animaciones y sonidos | `widgets/`, `motion/` |
| Energía con reglas fijas | `algorithm/energy_curve.dart` | | |
| Conversación que recomienda dónde | `algorithm/placement_advisor.dart`, `widgets/plan_conversation.dart` | | |
| Atrasadas y reagendar | `state/app_controller.dart` (`resolveOverdue`) | | |
| Calidad y recomendaciones | `algorithm/profile_indicators.dart`, `algorithm/insights.dart` | | |

Los textos de la insignia viven en `algorithm/algorithm_topics.dart`, con las cifras tomadas de las constantes del código.

## Reporte de ajustes tras la revisión (12-nov-2026)

**Por qué se hizo.** Al probar la versión de las fases 1 a 4, el autor pidió recuperar elementos que le gustaban (la hojita del título, la barra contraída con círculos) y corregir lo que no funcionaba bien (el resumen no seguía la hora, el Home se desplazaba de forma extraña, el calendario no se leía).

| Qué | Antes | Ahora | Por qué |
| --- | --- | --- | --- |
| Título | Solo «MoodyDo» | La hojita junto al nombre | Es característica de la app |
| Notificaciones | Solo «Marcar leídas» y «Limpiar» para todas | Tocar un aviso lo marca como leído; los vistos quedan leídos al cerrar el panel; deslizar a la derecha quita uno; «Limpiar» es un icono pequeño | Manejar cada aviso sin borrar todo |
| Hoja del Home | Aros y aura | Además, partículas que flotan, balanceo de viento, tallo, nervaduras curvas y brillo; sigue sin *shaders* | Que se sienta viva, como la esfera de antes |
| Resumen del día | Seguía mostrando como «próximo» algo que ya pasó | Dice «Ahora», «Lo próximo» y menciona lo que pasó sin marcar; se actualiza cada minuto | Que el mensaje sea realmente dinámico |
| Notas | Campo arriba | Campo abajo, sobre el teclado | Como un chat; es donde se espera |
| Barra de creación | Selector de tipo a la izquierda (bajaba con textos largos), avión, variables en tarjetas grandes | Selector Tarea/Evento/Nota encima de la barra; icono de guardar; botones centrados; **círculos pequeños**: cuándo, categoría, prioridad y cómo te sientes, y aparte en gris duración, energía y (solo eventos) si se mueve. Cada círculo despliega sus opciones debajo y se vuelve una píldora de color | Menos invasivo y más claro; lo escrito también llena los círculos |
| Tareas sin duración | Se les ponían 60 min | Se guardan sin duración, a la hora pedida; para buscar hueco se usa un tamaño nominal que no se guarda; el tiempo real se pregunta (opcional) al completar | Muchas tareas no tienen duración conocida |
| Límite y «se mueve» en tareas | Campos visibles | El límite solo se reconoce si se escribe; «se mueve» solo existe en eventos | No aplican a la mayoría de tareas |
| «Hoy a las 9» por la tarde | Se tomaba como 9 a. m. (ya pasada) | 9 p. m. si la mañana ya pasó y la noche no | Así funcionaba antes y es lo esperado |
| Calendario mensual | Solo se veía la hora | Líneas de columna y tarjetas de dos líneas con la hora corta y parte del título | Poder leer qué hay cada día |
| Home al desplazar | El encabezado se desplazaba y quedaba una franja oscura a medio plegar | Dos estados: un desplazamiento corto lo pliega del todo, volver arriba lo despliega, y un botón lo alterna; menos espacio entre los accesos y la lista | Se veía raro a medio camino |
| Tutorial | Mostraba la barra anterior | Muestra el selector encima, el botón de guardar y los círculos | Coherencia con la app |

Commits: `568a377`, `5094822`, `b25849d`, `83b81e1`, `c0bdc2d`.

## Reporte de la última ronda de mejoras

**Por qué se hizo.** Es la ronda previa a la revisión del director. El objetivo fue simplificar la app, mostrar la información de forma visual y respaldar cada cifra con las actividades reales que la producen. Se trabajó en cuatro fases, cada una probada antes de pasar a la siguiente, con un commit por fase en `develop`:

| Commit | Fase |
| --- | --- |
| `2222a49`, `d306390` | 1. Acceso, configuración inicial, tutorial y creación de actividades |
| `d80b15a` | 2. Perfil |
| `22113ba` | 3. Calendario |
| `24ca1fc`, `7bb19b7` | 4. Home, energía, accesos rápidos, notificaciones, logros y finalización |

### Fase 1 · Acceso, configuración y creación

| Qué | Antes | Ahora | Por qué |
| --- | --- | --- | --- |
| Figura central | Esfera dibujada con *shaders* | **Hoja animada** con aros, dibujada con trazos y degradados, en toda la app | En un Motorola la esfera se veía como un círculo plano: los *shaders* de precisión media fallan en algunas GPU. Sin *shaders* desaparece la causa |
| Configuración inicial | Larga, con días y horas disponibles | Nombre → categorías (color, icono y porcentaje exacto que debe sumar 100) → sueño → hasta 2 franjas de rendimiento con su horario → rutinas | Preguntar solo lo que el algoritmo usa. Si una franja choca con el sueño, se pregunta cuál corregir |
| Al terminar | Entraba directo a la app | Preparación progresiva (se ve cada parte guardada) y **tutorial interactivo**, repetible desde Ajustes, que termina con «Todo está preparado. Cuéntame, ¿qué tienes por hacer?» | Que la persona entienda la barra, los tipos, las variables y cómo decide el algoritmo |
| Disponibilidad | Días y horas marcados a mano | **Sale del sueño y de las rutinas:** las horas despierto son las disponibles | Era una configuración larga que repetía lo obvio. Agendar en sueño o en una rutina se permite con aviso, nunca se recomienda, y queda registrado |
| Barra de creación | «Guardar como nota» y «Borrar» | X para cancelar, ejemplos rotativos, selector tarea / evento / nota | Menos botones; el tipo se elige una vez y queda como icono |
| Vista previa | Formulario expandido | Tipo, título grande y **una fila fija** de variables; categorías en fila con colores; fecha y hora en ventanas pequeñas; satisfacción con 3 opciones; energía opcional | Que no salte al elegir y quepa en pantalla |
| Fechas en el texto | Solo se interpretaban | **Se resaltan** y se sincronizan con la vista previa en ambos sentidos | La persona ve qué entendió la app |
| Categoría | Se sugería a partir del texto | La elige siempre la persona | La sugerencia se equivocaba a menudo |
| Duración | Obligatoria | «No lo sé» o «Definir». Si no se sabe, se estima con el promedio de la categoría o 60 min, y se avisa | Sin duración no hay horario posible, pero obligarla frenaba la creación |
| Después de guardar | Volvía a la pantalla | Abre el **detalle** de lo creado con «Ir al inicio» y «Ver en calendario» | Confirmar qué se guardó |

### Fase 2 · Perfil

- **Encabezado:** inicial y nombre; engranaje que abre Ajustes (tema, formato de hora, sonidos, vibración, repetir tutorial o configuración); cuenta o «Invitado», estado y hora de la última sincronización, «Sincronizar», y entrar o cerrar sesión. Al cerrar sesión se vacía antes la cola de sincronización.
- **Tres indicadores**, y cada uno abre las actividades que lo justifican:
  - **calidad de planificación:** lo cumplido sin mover, frente a lo reprogramado, no hecho o eliminado;
  - **racha**, con el mejor día;
  - **cumplimiento semanal**, por día.
- **Rendimiento:**
  - distribución real frente a la deseada, con frases como «Esta semana dedicaste un 10 % más a estudio de lo previsto»;
  - completadas, reprogramadas y eliminadas;
  - días de más actividad;
  - franjas declaradas frente a las horas reales;
  - recomendaciones breves.
- **Preferencias:** categorías, descanso, rendimiento y rutinas, con los mismos editores de la configuración inicial.
- **Para mostrar lo eliminado** se registra su título y fecha, porque antes solo quedaba su identificador.

**Se quitó del Perfil y por qué:**

| Se quitó | Por qué |
| --- | --- |
| «Tiempo entre actividades» y «espera para vencidas» | Eran difíciles de entender. El margen sigue internamente en 10 min y lo ajusta la memoria por categoría. Una actividad pasa a estar **atrasada desde el día siguiente** |
| Jornadas, evolución, bandas de energía, satisfacción, «Cómo se calcula» y las gráficas de horas | Muchas cifras sin una lectura clara. Se reemplazaron por indicadores que se pueden abrir y comprobar |
| Notas | Pasaron a los accesos rápidos del Home |

### Fase 3 · Calendario

- **Vista mensual vertical**, al estilo del calendario de iOS:
  - semanas continuas, con el mes y las letras de los días fijos arriba;
  - unas dos semanas visibles;
  - tarjetas mínimas con parte del título y la hora de inicio: eventos en azul, tareas en verde y más delgadas, rutinas con su etiqueta;
  - «+N» cuando no caben.
- **Tocar un día** abre su línea de tiempo, y «‹ Mes» vuelve. Las rutinas se pueden tocar y editar desde ahí.
- **Se quitó** el selector «Día / Pendientes». Lo pendiente se consulta en el Home, y tener dos vistas para lo mismo confundía.

### Fase 4 · Home, energía, notificaciones, logros y finalización

| Qué | Ahora |
| --- | --- |
| Encabezado | Racha, «MoodyDo» que se reduce sin cortarse, y campana con contador |
| Saludo y resumen | «Hola, [nombre]» y una tarjeta que cambia según el día: libre (con «Ver mañana»), ocupado (5 o más actividades o 6 h), lo próximo, o todo hecho |
| Hoja | Más grande, con un aura que sigue el día: azul normal, verde va bien, naranja aviso, rojo mal (2 o más atrasadas, o energía menor que 25 %) |
| Energía | Barra bajo el resumen. Al tocarla se abre un **panel pequeño** con el porcentaje en color, «¿Cómo te sientes?» (seis estados, cada uno ajusta la energía), descanso e información. Con energía baja aparece un aviso de unos 3 segundos |
| Accesos rápidos | **Notas** (contador y creación), **Importantes** (por prioridad, con la línea de cómo influye) y **Reprogramadas** (horario original frente al nuevo, con el motivo) |
| Desplazamiento | La hoja se encoge a la izquierda; el saludo y el resumen quedan a la derecha. Al volver arriba se restaura todo |
| Notificaciones | Panel lateral derecho con historial, marcar leídas y limpiar. Tocar un aviso abre la actividad con sus acciones |
| Avisos del sistema | **Alarmas exactas** (`USE_EXACT_ALARM`), 10 minutos antes de tareas y eventos. El aviso de atrasadas se programa para las 9:00 del día siguiente, así llega con la app cerrada |
| Racha y logros | Número grande y centrado, mejor día que se abre, y logros como hitos en fila con **el día en que se desbloquearon**. Un logro nuevo se celebra en el Home y queda en el historial |
| Finalización | X que la deshace, mensaje breve, cómo te sientes, «¿Te gustó?» opcional y tiempo real con rueda o «No lo sé». Desmarcar no vuelve a preguntar. **Los eventos se marcan «Asistí»**, en azul, distintos de las tareas completadas |

**Notificaciones con retraso.** Llegaban unos 20 minutos tarde porque se programaban en modo inexacto, que Android agrupa en reposo. Ahora se usan alarmas exactas. Esto debe confirmarse en el teléfono.

**Se quitó en esta fase:** el mapa de 5 semanas y las estadísticas de la pantalla de racha (repetían el Perfil), y la energía y el logo del encabezado (ya están en el cuerpo del Home).

### Errores encontrados y corregidos

| Error | Corrección |
| --- | --- |
| Un registro de logros escuchaba cambios y guardaba el historial a la vez que la finalización, de modo que borraba las estadísticas recién sumadas | Los logros se revisan en orden, al final de cada finalización |
| La barra de creación quedaba fuera del contexto de navegación y no podía abrir el detalle | Se envolvió en su propio contexto |
| Con poco contenido, el Home no podía plegar su encabezado | El contenido tiene una altura mínima que permite plegarlo siempre |
| El panel de energía se desbordaba en pantallas de 390 px | Sus acciones pasan a una segunda línea cuando no caben |
| La vista mensual abría lejos de la semana actual | Abre en la semana actual |
| Varios desbordes en el tutorial, los editores y Ajustes | Textos flexibles y controles bajo sus etiquetas |

### Archivos eliminados

`moody_orb.dart`, `shaders/`, `availability_setup_sheet.dart`, `profile_stats.dart` (reemplazado por `profile_indicators.dart`), `profile_charts.dart`, `profile_section.dart` y `sleep_editor.dart`.

### Para verificar en el teléfono

Aquí no se pueden comprobar, y quedan pendientes:

- la hoja y el fondo en el Motorola;
- que las notificaciones lleguen a tiempo con la app cerrada;
- el teclado, el sonido y la vibración.

## Reporte de cambios del paso 12

**Por qué se hizo.** La app ya funcionaba, pero costaba usarla: el teclado aparecía sin pedirlo, el formulario quedaba muy expandido y el Perfil era un formulario largo en vez de un lugar para consultar estadísticas. Este paso mejora la interacción y la presentación sin reconstruir nada. El algoritmo solo cambia en lo acordado: la distribución de tareas sale del puntaje.

### Qué cambió

| Área | Por qué | Antes | Ahora |
| --- | --- | --- | --- |
| **Teclado** | Se abría al abrir tareas, cerrar paneles o navegar | El campo conservaba el foco y Flutter lo devolvía al cerrar un panel; había `autofocus` en dos sitios | Solo aparece al tocar un campo o un espacio del calendario (ver auditoría) |
| **Formato de hora** | Cada persona prefiere uno | Siempre 24 h | 12 h o 24 h en Ajustes, guardado en el dispositivo. Se aplica a calendario, tareas, rutinas, perfil, selectores, mensajes del algoritmo y notificaciones pendientes |
| **Formulario** | Ocupaba media pantalla | Selectores siempre abiertos, esfera como botón de envío | Elegir un valor deja una píldora con su X; quitarla no afecta a las demás. Botón de envío atenuado mientras faltan datos, y el mensaje nombra lo que falta: «Todavía necesitas indicar la categoría, la prioridad y la satisfacción.» |
| **Categoría detectada** | Evita elegirla a mano | Una sola sugerencia, por palabras fijas | Busca por primera palabra, palabras del nombre, raíz común y temas, sin distinguir tildes. Pueden salir varias. Es solo una sugerencia: nunca se asigna sola ni cambia el texto |
| **Distribución de tareas** | Decisión del usuario | Repartir, agrupar y alternar influían en el puntaje | Sale del puntaje y de Perfil. **Los valores guardados no se borran**: se ignoran |
| **Registro diario de energía** | Decisión del usuario | Pregunta diaria | Se conserva igual |
| **Rutinas y disponibilidad** | Horas preasignadas y mucho espacio | Almuerzo y bloque fijo con horas por defecto | Tarjetas compactas; al tocarlas se abre un panel con nombre, horas, días, Guardar y Eliminar. Sin horas preasignadas. Siguen siendo restricciones del algoritmo |
| **Registro** | El nombre y el cuestionario aparecían a destiempo | El cuestionario podía salir al iniciar sesión en un dispositivo nuevo | «¿Cómo quieres que te llame?» al crear la cuenta. Una cuenta que inicia sesión espera su primera descarga (máximo 8 s). El cuestionario aparece solo si es una cuenta nueva sin configurar |
| **Fin del cuestionario** | Terminaba de golpe | Salto directo a Home | Guarda primero y luego muestra lo guardado, «Listo, ya estoy conociéndote mejor. Empecemos a planificar» y pasa a Home. Si falla, lo dice. No simula cálculos |
| **Perfil** | Era un formulario largo | Todo editable, con una barra global «Guardar cambios» | Modo consulta: nombre y cierre de sesión arriba, estadísticas, recomendaciones y lo configurado. Cada sección se edita sola con su lápiz. Ajustes va en un desplegable |
| **«Márgenes» y «Cortesía»** | Nombres poco claros | Sin explicación | «Tiempo entre actividades» y «Espera antes de preguntar por una vencida», con una línea que explica cada uno. Función intacta |
| **Sueño** | Solo se cambiaba repitiendo el cuestionario | Solo lectura | Editable en su sección |
| **Notas** | Quitaban sitio a la planificación | En Home y Calendario | En Perfil → «Mis notas»: contenido y fecha de creación. Las antiguas no tienen ese dato y muestran «Modificada» con su última modificación |
| **Home** | Mucho espacio arriba | Esfera de 92 px; el tiempo libre como tarjeta | Esfera de 64 px; el tiempo libre es una línea fina que sigue siendo tocable |
| **Calendario** | Las actividades sin hora se comían la rejilla | Todas en tarjetas grandes | Dos tarjetas finas y «+N actividades sin horario». Al tocarla, la lista ocupa el sitio de la rejilla hasta «Cerrar» o hasta cambiar de día. Cabecera más baja; «Volver a hoy» pasa a «Hoy» junto a las flechas |
| **Satisfacción al terminar** | Desde el paso 11 no recibía datos | No se preguntaba | Fila opcional «¿Te gustó hacerla?» al completar (Sí 5, Más o menos 3, No 1) |

### Cómo se calculan las estadísticas

Si no hay datos suficientes, cada bloque explica qué falta. Ninguna cifra se rellena.

| Dato | Fuente | Se muestra con |
| --- | --- | --- |
| Completadas, cumplimiento, tiempo total y promedio | Memoria por categoría, que sobrevive a la retención | Al menos un resultado |
| Evolución semanal (4 semanas) | Tareas individuales | Dos semanas con resultados |
| Tiempo por categoría frente al deseado | Memoria y porcentajes elegidos | Algún tiempo registrado |
| Categorías por debajo de lo deseado | Lo anterior | 3 completadas y 10 puntos o más de diferencia |
| Jornadas (mañana 6–12, tarde 12–18, noche 18–24, madrugada 0–6) | **`completedAt`**: cuándo se hizo, no cuándo estaba planificada | 3 completadas en 30 días |
| Evolución de energía | Registros diarios (últimos 14) | 3 días |
| Completadas según energía (alta ≥ 66, media ≥ 33, baja) | Registros diarios y tareas | 2 días en al menos dos niveles |
| Satisfacción al terminar | `actualSatisfaction`, solo respuestas reales | 3 respuestas |

**Dos precisiones.** «Mes» significa **últimos 30 días**, porque los registros individuales se borran a los 30 días. Y `CategoryMemory` ahora asigna las completadas a la franja en que se terminaron: se aplica a los registros nuevos, sin reescribir los contadores históricos.

**Recomendaciones nuevas** (`insights.dart`), con su dato de origen: una categoría 15 puntos por encima o por debajo de lo previsto en 7 días (con al menos 2 h registradas), una categoría con 60 % o más del tiempo y una franja con 40 % o más de incumplimiento. Se muestran 3, con «Ver todas».

### Auditoría del teclado

| Componente | Resultado |
| --- | --- |
| `InputBar` | Suelta el foco si el teclado se cierra con Atrás y al tocar fuera. No lo pide al validar |
| Paneles y diálogos (`showMoodyDialog`, `showMoodySheet`) | Cierran el teclado al abrir |
| Rutas y `showDialog` (`KeyboardGuardObserver`) | Sueltan el foco al cerrar, sin devolverlo |
| Navegación y selector de fecha | Sueltan el foco |
| `recommendation_panel`, renombrar categoría | Se quitó `autofocus` |
| Nombre en Perfil | Antes era un campo a la vista; ahora es un diálogo que se abre al tocarlo, sin `autofocus` |

Solo quedan dos peticiones de foco en `lib/`, ambas con intención explícita: tocar un espacio libre para crear (`startAt`) y volver al texto si ya se escribía en la búsqueda de categorías. **La causa original es la más probable según el código, no está confirmada en un teléfono.** Las pruebas lo verifican con `testTextInput.isVisible`.

### Decisiones que se apartan de la especificación

- **Sugerencia de categoría:** la especificación pedía «una X para seleccionarla». Seleccionar es tocar el chip y la X descarta, porque en el resto del formulario la X siempre quita.
- **Jornadas:** en vez del selector Semana/30 días del plan, ambos periodos se ven a la vez, lo que facilita compararlos.
- **«Reportes a lo largo del día»:** no se encontró como agrupación independiente en el código. Lo cercano era la distribución de tareas, ya retirada, y el registro de energía, que se conserva por decisión del usuario.
- **«Esta semana» en las recomendaciones** se calcula con los últimos 7 días, no con la semana de calendario, para que no quede vacía los lunes. Su dato de origen lo indica.

### Efecto en las métricas del escenario de un mes

Son sintéticas. Las diferencias aparecieron en el commit que quitó la distribución del puntaje, el único de este paso que cambia cómo se puntúa. No prueban que el cambio sea mejor ni peor: el escenario es una sola simulación y cada decisión distinta altera las siguientes.

| Métrica | Antes | Ahora |
| --- | ---: | ---: |
| Tareas creadas / con recomendación | 61 / 58 | 63 / 60 |
| Intentos | 75 | 76 |
| Completadas · pospuestas · interrumpidas | 62 · 10 · 3 | 59 · 15 · 2 |
| Tasa de completado | 82,7 % | 77,6 % |
| Error absoluto medio de duración | 5,6 min | 6,1 min |
| Satisfacción media | 3,94 | 3,97 |
| Conflictos detectados | 10 | 6 |
| Tareas fijas movidas sin autorización | 0 | 0 |

## Reporte de cambios del paso 11

**Por qué se hizo.** La especificación del paso 11 pidió que MoodyDo dejara de ser un calendario con recomendaciones y pasara a ser un compañero de planificación: todo lo agendado pasa por el algoritmo, este aprende del comportamiento real por categoría y la interfaz se vuelve minimalista.

### Funcionalidad

| Qué cambió | Por qué | Antes | Ahora |
| --- | --- | --- | --- |
| **Categorías con porcentaje** | Saber cómo quiere repartir su tiempo cada persona | Texto libre, sin significado para el algoritmo | 3 a 10 categorías activas con porcentajes que suman 100 %. Se pueden añadir, renombrar y archivar sin perder historial |
| **Anotaciones** | Guardar algo no debe obligar a planificarlo | Toda tarea entraba a pendientes y contaba | «Guardar como nota»: sin datos obligatorios y fuera del algoritmo hasta convertirla |
| **Datos para planificar** | No se puede planificar bien sin ellos | Se podía guardar sin categoría ni prioridad | Exige categoría, prioridad, satisfacción y duración o «No lo sé» |
| **Guardar** | «Todo lo planificado pasa por el algoritmo» | Botón Guardar que ignoraba el análisis | La esfera es la acción principal; la nota es la única salida sin analizar |
| **Eventos** | Un compromiso ocupa un intervalo real | Duración inventada de 60 min | Inicio y fin, o «Todo el día», que bloquea ese día |
| **Análisis de lo pedido** | Ayudar a decidir, no solo guardar | Solo hora válida, ajustada o imposible | Revisa lo anterior y lo siguiente, margen, carga, energía, límite y tareas importantes afectadas |
| **Conflictos** | Dar salidas claras | Alternativas genéricas | Explica el choque y ofrece: mover la flexible (si tiene adónde ir), cerca, otro día o la mejor opción. Una fija nunca se ofrece |
| **Reprogramar** | Conversación breve | Buscaba horario directamente | «¿Cuándo quieres hacer esta actividad?», con texto libre o selector. Una fija pide antes quitar esa condición |
| **Espacio liberado** | Aprovechar lo que queda libre | No existía | Propone adelantar una tarea, una sola y sin encadenar cambios |
| **Memoria por categoría** | Aprender del comportamiento real | Patrones por hora, sin resultados por categoría | Tiempos, error y variabilidad, cumplimiento, puntualidad, reprogramaciones, no realizadas, respuestas de energía, franjas |
| **Márgenes aprendidos** | Cada persona y categoría es distinta | Sin margen | Error medio más media desviación, por categoría; margen inicial configurable mientras no hay historial |
| **Estados de cumplimiento** | Desaparecer de la agenda no es completar | Completada o no | Pendiente, programada, reprogramada, completada, no realizada y cancelada |
| **Vencidas** | Distinguir tarde, no hecha y ya no necesaria | Se podían marcar como completadas sin más | «¿Llegaste a realizarla?», con tres respuestas y tres estados; margen de cortesía; reprogramar y reagendar se cuentan aparte |
| **Completar** | Debe sentirse bien y ser rápido | Formulario de varias preguntas antes de guardar | Se marca al instante con animación y sonido; luego «¿Cómo te sientes para continuar?» y el tiempo real, opcional |
| **Energía** | No es una batería que baja | Reporte y desgaste por tiempo | Parte del sueño o del reporte; influyen tiempo, franja, dificultad, duración, descansos y respuestas. Nunca asume 100 % |
| **Descansos** | Registrar y aprender la recuperación | No existían | Dormir, siesta o pausa desde el indicador; aprende cuánto recupera cada tipo |
| **Energía baja** | Avisar sin interrumpir | No existía | Pregunta una vez al día; nunca bloquea; si hay cansancio ofrece descanso u otro momento |
| **Cuestionario** | Preguntar solo lo que se usa | 6 preguntas, algunas sin efecto real | 5: categorías, sueño, franjas productivas (máx. 2), disponibilidad y bloques fijos. Se quitaron concentración, energía baja y pausa |
| **Duración sugerida** | «No inventes duraciones» | Sugería la duración de concentración | Sale del historial de esa categoría (3 o más muestras) y se confirma |
| **Perfil** | Centralizar lo aprendido | Solo formularios | Racha, recomendaciones con sus datos de origen, categorías, evolución de energía, cómo se calcula y qué se recuerda |
| **Detalle de categoría** | Consultar la memoria | No existía | Métricas, recomendaciones y actividades filtradas por semana |
| **Retención** | Conservar 30 días los registros individuales | Se guardaba todo | Borra completadas y canceladas tras 30 días, en local y en Firebase; la memoria y la racha se conservan |
| **Logros** | No incentivar hacer más a cualquier costo | «Imparable: completa 25 tareas» | Constancia, cumplir el plan, estimar bien y no mover. La regla de la racha es visible |
| **Notificaciones** | Avisar de lo próximo | Al empezar | Los eventos avisan 15 min antes; notas y eventos de todo el día no generan aviso a una hora |
| **Sonidos** | Las acciones importantes deben sentirse | No había | Completar, confirmar, aceptar y aviso, con interruptor en Perfil |

### Interfaz

| Qué cambió | Por qué | Antes | Ahora |
| --- | --- | --- | --- |
| **Dirección artística** | Minimalista y elegante, con personalidad | Tarjetas con borde, muchos datos y texto | Blanco, mucho aire, azul y verde sólidos, y una sola acción destacada por pantalla |
| **Tipografía** | Jerarquía clara y uso sin conexión | Outfit, descargada al abrir | Nunito incluida en la app, con tres niveles marcados |
| **Tarjetas y relieve** | Destacar solo lo importante | Bordes y paneles por todas partes | Tarjetas simples con sombra suave; relieve solo en el botón principal |
| **Home** | Responder «¿Qué tengo que hacer hoy?» | Saludo, métricas, «En este momento», «¡Tú puedes!» | Eje centrado: esfera, pregunta, progreso y línea de tiempo con ocupado, libre y rutinas |
| **Encabezado** | Datos clave sin ocupar espacio | Métricas grandes en el cuerpo | Racha y energía estimada a la izquierda, identidad al centro, notificaciones a la derecha |
| **Navegación** | Sencillez | Calendario, Inicio, Racha; Perfil arriba; menú lateral en pantallas anchas | Calendario, MoodyDo y Perfil abajo a la derecha, sin menú lateral. La racha pasa a Perfil |
| **Calendario** | Ver el día completo | Lista de tareas | Rejilla de 24 horas: tocar un espacio crea a esa hora |
| **Barra de creación** | Conversación breve | Fila horizontal de campos | Campo que crece, categoría con búsqueda y cuatro iconos (Tiempo, Energía, Prioridad, Satisfacción) |
| **Satisfacción** | Tres opciones claras | Cuatro etiquetas | Me entusiasma, me da igual, me cuesta |
| **Panel de la esfera** | Ágil y claro | Puntajes y chips técnicos, 950 ms de espera | Mensaje breve, avisos y opciones comparables; 450 ms de análisis |

### Orden del código

- **Encabezado en cada archivo de `lib/`**: qué hace, quién lo usa, de qué depende y notas. `tool/update_file_headers.py` calcula «Usado por» y «Depende de» desde los `import` reales; con `--check` avisa si quedaron desactualizados y si hay archivos huérfanos. Hoy no hay ninguno.
- **Archivos eliminados**: `greeting_engine.dart`, `greeting_header.dart`, `slot_scoring_debug_panel.dart` y su prueba.
- **Archivos nuevos en `lib/`**: `plan_advisor`, `category_memory`, `category_rules`, `energy_estimator`, `insights`, `models/category`, `retention_service`, `sound_service`, `category_share_editor`, `day_timeline`, `moody_dialogs`, `completion_burst` y `category_detail_screen`.
- **Nueva dependencia**: `audioplayers` (Flutter no reproduce audio propio). **Se quitó** `google_fonts`.

### Se retiró de la interfaz

**Posponer** e **Interrumpida** ya no tienen botón: se reemplazan por Reprogramar y por la pregunta de vencidas. Su lógica sigue en `AppController` y en las pruebas. También salieron de Home el saludo con frases, las métricas y el botón «¡Tú puedes!».

### Errores encontrados y corregidos

| Error | Cómo se detectó | Corrección |
| --- | --- | --- |
| Tras mover una tarea, el espacio liberado proponía adelantar **esa misma tarea** | Prueba de regresión de reprogramar | Se excluye la actividad movida; tiene su prueba |
| Los espacios libres ignoraban las rutinas («Libre 8 h» sobre el almuerzo) | Capturas de la app | Home y Calendario muestran las rutinas como tiempo ocupado |
| «Hoy» y «Mañana» usaban el reloj real y no el de la app | Capturas con el reloj de pruebas | Las etiquetas usan el reloj de la app |
| Convertir una nota incompleta dejaba al usuario sin salida | Revisión contra la especificación | El panel pregunta el dato que falta y abre su control |
| Un día sin horario podía quedar con la energía de ayer llevada a cero | Diseño del estimador | Un reporte viejo ya no se arrastra |
| La racha se habría perdido al borrar registros antiguos | Diseño de la retención | Los días activos se archivan antes de borrar |

## El algoritmo a fondo

### Qué tipo de algoritmo es

Es un **algoritmo heurístico multicriterio basado en reglas, con restricciones duras, puntuación ponderada y aprendizaje estadístico acotado**.

- **Heurístico:** busca una solución buena y razonable en poco tiempo, sin garantizar la óptima. Encontrar la agenda perfecta de una semana es un problema de asignación combinatorio, y además la "mejor" agenda depende de preferencias que cambian. Una regla razonable, rápida y explicable sirve más que un óptimo teórico con datos inciertos.
- **Multicriterio:** combina siete criterios en un puntaje.
- **Con restricciones duras:** primero descarta lo imposible; lo que no cabe nunca se ofrece, por bueno que parezca.
- **Determinista:** con los mismos datos da siempre el mismo resultado, lo que permite probarlo y explicarlo.
- **Explicable:** cada recomendación puede justificarse con sus datos.
- **Aprendizaje estadístico, no ML:** usa medias, conteos y desviaciones del historial. No entrena un modelo, no usa servicios externos ni IA generativa.

**Por qué no un modelo de aprendizaje automático:** con pocos datos de cada persona no se entrenaría bien, sus decisiones serían difíciles de explicar, y un error de agenda se paga caro. El anteproyecto también parte de un modelo heurístico (§5.4).

### Flujo completo

```
Texto → Interpretación → Validación → PlanAdvisor → Opciones → El usuario elige → Se guarda → Memoria
                                         ↓
              Generador de espacios + Puntaje + Memoria + Energía
```

### 1. Interpretación (`input_interpreter_service.dart`)

Reglas en español que extraen título, fecha, hora («a las ocho de la noche»), rango («de 8 a 10»), duración («durante dos horas», «media hora») y fecha límite («antes del viernes»), y quitan muletillas como «quiero» o «tengo que». También devuelve la posición de cada expresión en el texto original, para resaltarla y poder quitarla. Desde la última ronda **no sugiere la categoría**: la elige siempre la persona. Lo que no se dijo no se inventa.

### 2. Validación (`Task.validateForPlanning`, `input_bar.dart`)

La importancia siempre (una tarea empieza en media). La categoría y la satisfacción, si la importancia es alta o media (la satisfacción no en «Deberes personales»); los eventos piden todo. Lo que falta se pide en una línea sin borrar el texto. La duración de una tarea es opcional y no se inventa: se guarda sin ella; para buscar hueco sin hora pedida se usa un tamaño nominal (promedio de la categoría con 3 o más muestras, o 30 min) que no se guarda. La energía de la actividad no se pregunta.

### 3. Restricciones duras (`available_slot_generator.dart`)

Toma las horas despierto de cada día (del despertar a la hora de dormir; sin datos de sueño, de 7:00 a 22:00) y les resta rutinas, eventos, eventos de todo el día y tareas con hora y duración conocidas. La disponibilidad marcada a mano ya no se pregunta. Agendar en sueño o en una rutina solo ocurre si la persona lo pide y lo confirma, y se registra. Recorta a ahora, a la fecha límite y a un horizonte de 14 días. Las tareas sin duración no bloquean, porque no se inventa cuánto ocupan.

### 4. Puntuación (`pillar_scorer.dart` y `slot_scorer.dart`)

**La nota que decide** es la de 0 a 10 por pilares (`pillar_scorer.dart`). Cada pilar da puntos fijos:

| Pilar | Puntos |
| --- | ---: |
| Energía y franjas | 3 |
| Importancia | 1,5 |
| Jornada pedida | 1,5 |
| Fecha límite | 1 |
| No juntar lo exigente | 1 |
| Carga del día | 0,75 |
| Historial en la jornada | 0,75 |
| Variedad del día | 0,5 |

La tabla completa y su justificación están en `docs/ALGORITMO.md` §3.4.

**El puntaje anterior, de 0 a 100,** se usa solo para redactar las explicaciones con datos y en el asesor del escenario de un mes. Cada inicio posible recibe de 0 a 100:

| Criterio | Peso | Qué mide |
| --- | ---: | --- |
| Prioridad | 0,22 | Alta, media o baja de la tarea |
| Energía | 0,18 | Energía de la curva en esa ventana frente al gasto esperado de la categoría |
| Urgencia | 0,18 | Cercanía de la fecha límite (7 días) |
| Hora deseada | 0,14 | Distancia a lo pedido; sin hora pedida, lo importante o urgente tiende a ubicarse antes |
| Satisfacción | 0,10 | Cuánto la disfruta |
| Preferencias | 0,10 | Franjas productivas, horas preferidas y evitadas, energía percibida e historial por franja. Desde el paso 12 no usa la distribución de tareas |
| Balance de categorías | 0,08 | Si esa categoría recibe menos o más tiempo del deseado |

**Ponderación de categorías.** `balance = 50 + 2 × (deseado% − real%)`, acotado a 0–100, donde *real* es la parte de los minutos de esa categoría en los 14 días que terminan el día de la franja. Es una preferencia: con peso 0,08 nunca supera a un vencimiento. No se confunde con la prioridad de cada tarea.

**Por qué "hora deseada" hace también de adelanto.** La prioridad y la urgencia valen igual en todas las franjas de una misma tarea, así que por sí solas no ayudan a elegir entre ellas. Por eso, sin hora pedida, la presión de prioridad y urgencia favorece las franjas cercanas.

### 5. Conversación y ubicaciones (`placement_advisor.dart`, `plan_conversation.dart`)

La conversación recomienda **dónde** (día, jornada y posición) y la persona marca la hora. `PlacementAdvisor` divide el día en jornadas ajustadas al sueño, puntúa cada hueco libre en su punto medio y devuelve hasta tres ubicaciones (todas del mismo día si el día es fijo, repartidas si hay margen, una sola si solo cabe una). `checkTime` revisa un horario pedido: cruces, rutina, sueño, vecinos y, si es importante, una jornada claramente mejor. Los flujos completos están en `docs/ALGORITMO.md`.

`plan_advisor.dart` sigue debajo: arma las opciones que se guardan y lo usan las pruebas y el escenario de un mes.

### 5b. Asesor de planificación (`plan_advisor.dart`)

Es la entrada que guarda. Devuelve un `PlanDecision` con estado, mensaje, avisos y hasta tres opciones.

| Situación | Respuesta |
| --- | --- |
| Falta la duración | Pregunta, sugiere del historial si hay datos o permite dejarla sin horario |
| Sin hora pedida | Las mejores opciones del motor; si dio una fecha, de ese día, más «dejarla sin hora» |
| Hora pasada | No se puede elegir; ofrece otras |
| Libre, sin inconvenientes | Confirmación sencilla |
| Libre, con observaciones | Avisos y alternativas: nada bloquea |
| Choca con flexible | Mover la flexible (solo si tiene adónde ir), cerca o la misma hora otro día |
| Choca con fija o rutina | Lo explica y ofrece solo alternativas viables |

**Qué revisa con una hora pedida:** si una actividad importante anterior terminará a tiempo, si hay margen antes de la siguiente, si el día está cargado (85 % o más de lo disponible, o demanda alta de energía), el límite, el horario habitual, la energía proyectada en tareas exigentes, si una tarea importante se quedaría sin espacio antes de su fecha, y los patrones de la categoría.

**Nunca aplica nada:** el usuario elige, y `applyPlanOption` rechaza cualquier intento de mover una actividad fija.

### 6. Memoria por categoría (`category_memory.dart`)

Guarda agregados, no tareas: por eso sobrevive a la retención. Cada resultado se suma una sola vez (`statsRecorded`), y reabrir una tarea lo resta.

| Uso | Regla |
| --- | --- |
| Margen | Con 3 o más muestras: error medio positivo + media desviación, máximo 120 min. Antes, el margen inicial del perfil |
| Duración sugerida | Con 3 o más muestras: promedio real redondeado a 5 min. Siempre se confirma |
| Patrón de reprogramación | Con 5 o más registros y 40 % o más de reprogramaciones |

**El margen no alarga la tarea:** el hueco debe alojar duración + margen, pero se guarda solo su duración. Si no hay espacio con margen, se ofrecen los que caben justos.

**Variables guardadas por categoría:** muestras, estimado, real, error y su cuadrado (variabilidad), minutos dedicados, completadas, tarde, no realizadas, canceladas, reprogramadas, aceptadas, rechazadas, respuestas de energía, satisfacción, y cumplidas e incumplidas por franja.

**Por usuario:** categorías y porcentajes, franjas productivas, sueño, descansos por tipo con su recuperación observada, cambios de preferencias, y días activos archivados.

### 7. Energía (`energy_curve.dart`)

Reglas fijas, como en un juego; durante el día no se pregunta.

- **Partida:** «¿Cómo amaneciste?» (100, 85 o 70 %); sin respuesta, 100 %.
- **Curva:** baja en línea recta hasta 5 % a la mitad del margen de acostarse; en las franjas productivas (modo Focus) a la mitad de velocidad. La pendiente se calcula para llegar justo a 5 %.
- **Completar:** tarea −3 %; evento −6 % −2 %/h (máx. −16 %); multiplicado por la carita (superfeliz ×1, normal ×1,25, aburrida ×1,5). Queda en la tarea (antes y después) y en la memoria de la categoría.
- **Descansos:** +8 % cada 30 min, hasta +16 % al día.
- **Puntaje:** la energía de la ventana menos el gasto esperado (promedio de la categoría con 3 o más, o el gasto base), frente a lo que pide la importancia.
- **Cerca de dormir** (3 h o menos), con energía baja y pendientes: propone descansar o mover algo, una vez al día.

### 8. Vencidas y cumplimiento

Una actividad se considera atrasada **desde el día siguiente** al programado (o al de su límite). Se quitó el margen de cortesía configurable. A las 9:00 de ese día llega un aviso programado de antemano. **El atraso por sí solo no cambia su estado.**

| Respuesta a «¿Llegaste a realizarla?» | Estado | Memoria |
| --- | --- | --- |
| Sí, olvidé marcarla | Completada, con finalización y confirmación por separado | Completada; tarde si pasó su límite |
| No, quiero reagendarla | No realizada; al reubicarla se reabre y suma `reagendaCount` | No realizada, que se conserva |
| Ya no la necesito | Cancelada | Cancelada: no cuenta como incumplir |

**Reprogramar** es cambiarla antes de incumplirla; **reagendar**, después. Se cuentan por separado. Si ya se reagendó antes, se recuerda sin culpar.

### 9. Recomendaciones del perfil (`insights.dart`)

Solo aparecen con 5 o más registros y siempre muestran sus datos de origen. Describen lo observado sin afirmar causas: *«Tus tareas de estudio suelen necesitar más tiempo del que estimas. 6 tareas: estimas 60 min y tardas 90 min»*. Si la conducta contradice las franjas declaradas, sugiere revisarlas, pero **nunca cambia el perfil sola**. Desde el paso 12 también comparan el tiempo real con el deseado y señalan las franjas donde cuesta cumplir (ver el reporte del paso 12).

### 10. Retención (`retention_service.dart`)

Una vez al día borra las completadas y canceladas de más de 30 días que ya estén en la memoria. **Nunca** toca lo pendiente, lo no realizado, el perfil ni la memoria. La lápida lleva el borrado a Firebase y los días activos se archivan para no perder la racha.

### 11. Racha

Un día cuenta si se completó al menos una actividad, y la racha sigue viva si la última fue ayer. Mide constancia, no cantidad ni horas; descansar un día solo reinicia el contador. Cada logro guarda el día en que se desbloqueó (`achievementsUnlocked` del historial del perfil).

## Modelo de datos

**Anotación, tarea y evento** comparten `Task`:

| | Anotación | Tarea | Evento |
| --- | --- | --- | --- |
| Marca | `isNote: true` | `type: task` | `type: event` |
| Obligatorio | Título | Categoría, prioridad, satisfacción y duración o «No lo sé» | Fecha, inicio y fin (o `allDay`), categoría, prioridad, satisfacción |
| Fecha y hora | No | Opcionales | Obligatorias salvo `allDay` |
| Por defecto | — | Reprogramable | Fija |
| Algoritmo | No interviene | Se planifica | Es una restricción |

**Campos añadidos a `Task`** (todos opcionales; los datos antiguos se siguen leyendo): `isNote`, `allDay`, `resolution` (`notDone`, `cancelled`), `resolvedAt`, `confirmedAt`, `rescheduleCount`, `reagendaCount`, `statsRecorded`, `createdAt`. El estado es un valor derivado (`Task.status`). Un evento sigue guardando `durationMinutes`, calculado de su intervalo. La fecha límite y el horario son campos distintos.

**Correspondencias:** prioridad = `importance` (1 a 3); demanda de energía = `complexity` (poca 1, media 3, mucha 5); satisfacción = `satisfaction` y `mood` (me entusiasma 5/`happy`, me da igual 3/`neutral`, me cuesta 1/`tired`).

**Añadido a `UserProfile`:** `categories`, `sleepWindow`, `productivePeriods`, `graceMinutes`, `defaultMarginMinutes` y, en `history`, `categoryStats`, `restStats`, `preferenceChanges`, `archivedActiveDays`, `archivedCompleted`.

**Migración:** ninguna clave existente cambió. Un perfil anterior entra a Home con categorías iniciales y ve en Perfil una tarjeta discreta para completar lo que falta, sin perder su historial. Las tareas cerradas antiguas se suman una vez a la memoria al cargar. `taskDistributionPreferences` se conserva en los datos, pero el puntaje ya no lo lee.

## Mapa del código

El mapa completo, con dónde está cada pantalla y qué tocar para cambiar cada cosa, está en [lib/MAPA.md](lib/MAPA.md). Las carpetas y los archivos van en español; las clases y funciones, en inglés.

```
lib/
  pantallas/       Lo que se ve, una carpeta por sección
                   (dentro: pantallas/ son páginas completas y componentes/, sus piezas)
  comun/           diseno/, componentes/ y navegacion/ que usan varias secciones
  algoritmo/       Decisiones. Dart puro, sin interfaz
  modelos/         Actividad, perfil, categorías, registro diario
  servicios/       Guardar, interpretar el texto, notificar, sonidos
  estado/          Controlador de la app, sesión y preferencias del teléfono
  sincronizacion/  Firebase: identidad, Firestore, migración de invitado
  demostracion/    Escenarios de un mes y de la semana
tool/              Carga de la cuenta, exportar escenario, icono, sonidos y encabezados
test/              Pruebas; test/firestore_rules con las reglas
docs/              ALGORITMO.md, el artifact de diseño y anteproyecto.pdf
```

Los reportes anteriores de este documento nombran los archivos como se llamaban en su momento.

Cada archivo de `lib/` empieza con su descripción. Tras cambiar `import`, ejecuta `python tool/update_file_headers.py`.

## Persistencia, sincronización y seguridad

**Local-first:** el dispositivo es la fuente de verdad, en `SharedPreferencesAsync` con prefijo `guest/` o `user/<uid>/`. Todo funciona sin conexión.

```
users/{uid}                        { profile, profileUpdatedAtMs, schemaVersion, syncedAt }
users/{uid}/tasks/{taskId}         { ...Task, updatedAtMs, deletedAtMs|null, syncedAt }
users/{uid}/dailyLogs/{yyyy-MM-dd} { dateKey, energy, mood, skipped, updatedAt, updatedAtMs, syncedAt }
```

- **Sincronización:** cola persistente y sin duplicados, subidas que no pisan versiones más nuevas, descargas incrementales por el sello del servidor y reintentos. Gana la escritura más reciente.
- **Invitado:** nunca escribe en Firestore.
- **Reglas:** solo el dueño lee y escribe lo suyo; se validan forma, tipos y sello del servidor. Un evento necesita fecha y hora, salvo los de todo el día. **Publicadas en `moodydo-783ef` el 4-nov-2026** tras pasar en el emulador.
- **Credenciales:** solo en Firebase Authentication. `firebase_options.dart` y `google-services.json` son configuración pública del cliente.

## Notificaciones y sonidos

**Notificaciones locales** (`flutter_local_notifications`, sin Firebase ni conexión):

- Tareas y eventos 10 minutos antes.
- Atrasadas: un aviso programado para las 9:00 del día siguiente (llega con la app cerrada) y, con la app abierta, uno inmediato como máximo una vez al día.
- Tocar un aviso abre su actividad, también si la app estaba cerrada.
- Historial en el panel lateral derecho (avisos, atrasos y logros), con marcar leídas y limpiar.
- Id estable por tarea: sin duplicados; se actualizan al editar y se cancelan al completar o borrar.
- Android: `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `USE_EXACT_ALARM` y receptores configurados. La programación es **exacta**, incluso en reposo; si el sistema no lo permite, se usa la inexacta.

**Sonidos** (`assets/sounds/`): tonos originales generados con `tool/generate_sounds.py`. Se silencian en Ajustes (engranaje del Perfil).

## Escenario de prueba y cuenta

`lib/demo/week_scenario.dart` describe a un estudiante que trabaja, del **lunes 9 al domingo 15 de noviembre de 2026**: 41 tareas y eventos y 7 registros diarios, con clases y reuniones fijas, turnos, jornada sobrecargada (jueves), evento de todo el día, gimnasio flexible autorizado, prioridades, duraciones y límites distintos, duración desconocida, sin hora, vencida, reprogramada tres veces, completada tarde, no realizada, cancelada, nota e historial para la memoria.

```powershell
flutter run -d edge --dart-define=MOODYDO_DEMO_WEEK=true   # verlo sin Firebase
```

**Carga en Firebase** (cuenta de demostración `demo.moodydo@example.com`, solo `moodydo-783ef`):

```powershell
dart run tool/export_week_scenario.dart
cd test/firestore_rules; npm install; cd ../..
$env:MOODYDO_TEST_EMAIL = "demo.moodydo@example.com"
$env:MOODYDO_TEST_PASSWORD = "<contraseña de prueba>"
node tool/seed_test_account.mjs
Remove-Item Env:MOODYDO_TEST_PASSWORD
```

La contraseña solo se lee de la variable de entorno; no queda en archivos ni en Firestore. Solo escribe documentos `week2026-*`, conserva el perfil y los días con registro ya existentes y no toca nada más.

**Estado de la cuenta.** `demo.moodydo@example.com` existe en `moodydo-783ef` desde el 5-nov-2026 con la semana cargada: 41 tareas y eventos, 7 registros diarios y el perfil. Su contraseña no está en este repositorio; la tiene el autor. La cuenta anterior, `usuario@example.com`, no se usa porque su contraseña se perdió. La última ronda no cambió el formato de los datos (los campos nuevos son opcionales), así que no hizo falta volver a cargarla.

**Verificado en emuladores** con las reglas reales y dos ejecuciones seguidas: primera, 41 tareas, 7 registros y perfil; segunda, 41 documentos en total, registros y perfil conservados.

## Pruebas

```powershell
flutter analyze
flutter test
cd test/firestore_rules; npm install; npm test   # requiere Java 11+
```

**Resultados del 12-nov-2026 (tras los ajustes):**

| Verificación | Resultado |
| --- | --- |
| `flutter analyze` | Sin incidencias |
| `flutter test` | **390 de 390** |
| Reglas en el emulador | 9 de 9 |
| Encabezados (`tool/update_file_headers.py --check`) | 95 archivos, sin cambios pendientes ni huérfanos |
| `flutter build web --release` | Correcto (con la semana de prueba) |
| APK release | Correcto: `build/app/outputs/flutter-apk/app-release.apk` (58 MB), compilado con Gradle limitado a 3 GB |
| Capturas a 390×844 en Edge | Home desplegado y plegado, panel de energía, Perfil, Calendario mensual y día, configuración inicial y tutorial, en modo claro |

**Escenarios de la última ronda:**

| Escenario | Dónde |
| --- | --- |
| Expresiones resaltadas y su posición en el texto | `input_interpreter_service_test` |
| Disponibilidad desde el sueño, fuera de horario y duración estimada | `plan_advisor_test`, `available_slot_generator_test` |
| Indicadores del Perfil y sus actividades | `profile_indicators_test`, `widget_test` grupo perfil |
| Resumen del día y aura de la hoja | `day_summary_test`, `widget_test` grupo home |
| Panel de energía, accesos rápidos, aviso de energía baja y plegado | `widget_test` grupo home |
| Notificaciones exactas, 10 min antes, atrasadas al día siguiente, historial y abrir la actividad | `notification_service_test`, `widget_test` |
| Logros con fecha y su celebración | `widget_test` |
| Finalización, X que la deshace y «Asistí» en eventos | `widget_test` grupo completar |
| Configuración inicial, preparación y tutorial | `widget_test`, `session_test` |
| Calendario mensual, día y rutinas editables | `widget_test` grupo calendario |

**Escenarios del paso 12:**

| Escenario | Dónde |
| --- | --- |
| Teclado | `widget_test`, grupo teclado (`testTextInput.isVisible`) |
| Formato horario | `widget_test`, grupo formato de hora |
| Formulario | `widget_test`, grupo captura; `input_interpreter_service_test` |
| Perfil y notas | `widget_test`, grupo perfil |
| Rutinas | `widget_test`, grupo perfil; `available_slot_generator_test` para la restricción |
| Calendario | `widget_test`, grupo calendario |
| Registro y cuestionario | `session_test`, `widget_test` |

**Los 35 escenarios del paso 11:**

| Casos | Dónde | Tipo |
| --- | --- | --- |
| 1–9 Captura y creación | `widget_test` (grupo captura), `input_interpreter_service_test` | Interfaz y lógica |
| 10–13 Prioridad, porcentajes, límites, solapes | `plan_advisor_test`, `week_scenario_test` | Lógica |
| 14–15 Duraciones y márgenes | `category_memory_test`, `plan_advisor_test` | Lógica |
| 16 Energía y franjas | `energy_estimator_test`, `plan_advisor_test` | Lógica |
| 17–20 Sobrecarga, conflictos, fijas, espacio liberado | `plan_advisor_test`, `week_scenario_test`, `category_memory_test`, `widget_test` | Lógica e interfaz |
| 21–25 Tiempos, errores, reprogramar, no realizadas, tarde/no/cancelar | `category_memory_test`, `widget_test` | Lógica e interfaz |
| 26 Energía tras completar | `energy_estimator_test` | Lógica |
| 27 Muestras insuficientes | `category_memory_test` | Lógica |
| 28 Métricas tras borrar registros | `retention_test` | Lógica |
| 29–30, 35 Home, perfil, navegación y persistencia | `widget_test` | Interfaz |
| 31 Animaciones y sonidos | `widget_test`, con un reproductor simulado | **Parcial:** no se oye el audio |
| 32 Notificaciones | `notification_service_test`, con un programador simulado | **Parcial:** sin entrega real |
| 33–34 Sin internet y reconexión | `sync_service_test`, con una nube simulada | **Parcial:** sin red real |

## Pendientes y limitaciones

**Requiere una acción externa**

- **Validación con usuarios reales** (fase 4 del anteproyecto).

**No verificado en un teléfono**

- Comportamiento real del teclado, entrega de notificaciones, audio y háptica, fluidez y safe areas. El APK compila, pero no se ha instalado.

**Limitaciones conocidas**

- **Interpretación:** son reglas; no entiende cualquier frase. Si duda, pregunta.
- **Conflictos en dos dispositivos:** la memoria vive en el documento del perfil y gana la escritura más reciente, de modo que dos dispositivos sin conexión pueden perder algún conteo.
- **Lápidas:** el borrado elimina el contenido en Firestore, pero queda un documento mínimo para avisar a otros dispositivos.
- **Recomendaciones no implementadas:** comparar la energía de la tarde con los reportes y comparar por dificultad de la tarea.
- **Notas antiguas:** no tienen fecha de creación; muestran su última modificación e indican que es eso.
- **Franjas históricas:** los contadores anteriores al paso 12 pueden seguir atribuidos a la hora planificada.
- **Eventos de todo el día:** siempre bloquean el día, incluso un cumpleaños que no impida hacer otras cosas.
- **Validación con usuarios reales:** pendiente (fase 4 del anteproyecto). Las métricas actuales son sintéticas.

## Requisitos del anteproyecto y estado de cumplimiento

Fuente: `Algoritmo_de_Planificación.pdf`. La columna *Origen* distingue:

- **A**: requisito del anteproyecto.
- **D**: decisión tomada durante el desarrollo.
- **P**: propuesta nueva de los pasos 9 a 11.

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
| Reporte de métricas | A (§4.1) | Parcial | Perfil con indicadores justificados por actividades (`profile_indicators.dart`) y detalle por categoría, informe del escenario | Falta exportar métricas para el informe de validación con usuarios. |
| Interfaz minimalista de dos secciones (planificación y reportes) | A (§4.2.3) | Implementado con ajustes | Inicio y Calendario (planificación) y Perfil (reportes) | D: la sección Calendario se separó del inicio por usabilidad. |
| Prototipo Android (APK) | A (obj. 3) | Compila (debug) | `flutter build apk --debug`, 5-nov-2026 | Falta probarlo en un dispositivo y firmar el release. |
| Validación con usuarios reales (SUS, cumplimiento, satisfacción, adaptabilidad) | A (obj. 4, fase 4) | Pendiente | Solo hay métricas sintéticas | Etapa de validación del trabajo de grado; no se puede simular. |
| Evaluación comparativa frente a planificación manual | A (§4.1) | Pendiente | — | Diseñar el protocolo en la fase 4. |
| SRS, diseño (UML, base de datos) e informe | A (§4.3) | Fuera del código | — | Documentos académicos; este README sirve de insumo. |
| Sin iOS/Web ni sincronización multiplataforma | A (§4.1 limitaciones) | **Desviación consciente** | Web solo para desarrollo; Firebase | P/D: el usuario pidió cuentas y nube. Se documenta como ampliación: web no es entregable y el invitado conserva un uso solo local. |
| Sin integraciones externas, colaboración ni análisis clínico | A | Respetado | — | El ánimo no se usa para diagnosticar. |
| Cuestionario inicial, categorías con porcentaje, memoria por categoría, retención, invitado/cuenta, migración | P | Implementado | `session_test`, `widget_test`, reglas | Refuerzan el perfil heurístico y la validación. |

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
| Tareas creadas / agendadas con recomendación | 63 / 60 |
| Sin espacio viable | 3 |
| Intentos: completadas · pospuestas · interrumpidas | 59 · 15 · 2 (77,6 % completadas) |
| Error absoluto medio de duración | 6,1 min |
| Satisfacción media | 3,97 / 5 |
| Replanificaciones propuestas / aplicadas | 22 / 21 |
| Tareas fijas movidas sin autorización | 0 |
| Propuestas del usuario evaluadas / respetadas tal cual | 14 / 6 |

> Las secciones siguientes son el registro histórico de pasos anteriores. Describen el proyecto tal como estaba en su momento; lo vigente está arriba.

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


# Qué hace: mantiene el encabezado de cada archivo de lib/: escribe "Qué hace" y
#   "Notas" desde la tabla de abajo y calcula "Usado por" y "Depende de" leyendo
#   los import reales, para que nunca queden desactualizados.
# Uso: python tool/update_file_headers.py        (escribe)
#      python tool/update_file_headers.py --check (solo avisa; falla si hay diferencias)
# Notas: los archivos generados, como firebase_options.dart, no llevan encabezado.
import os
import posixpath
import re
import sys

ROOT = os.path.join(os.path.dirname(__file__), '..')
LIB = os.path.join(ROOT, 'lib')
SKIP = {'firebase_options.dart'}

DOCS = {
    'servicios/barra_del_navegador.dart': ('En la web, la barra de estado del teléfono toma el color de la luz de arriba.', 'Elige la versión del navegador o una vacía.'),
    'servicios/barra_en_navegador.dart': ('La barra de estado en el navegador: color, borde de arriba y cuánto tapa.', None),
    'servicios/barra_sin_navegador.dart': ('La barra de estado fuera del navegador: no hace nada.', None),
    'pantallas/entrada/pantallas/confirmar_correo.dart': ('13 · Confirmar el correo al crear la cuenta: se toca el enlace y la app sigue sola.', 'Las cuentas de Google no pasan por aquí.'),
    'comun/componentes/sin_conexion.dart': ('El icono de sin conexión junto a las notificaciones: cuánto falta por subir y cuándo ya se sincronizó.', 'Desaparece al sincronizar.'),
    'pantallas/planificar/pantallas/espacio_libre.dart': ('P3 · El espacio que quedó libre: se marca una opción, se confirma abajo y se ve por qué tiene esa nota.', None),
    'modelos/rutina.dart': ('Una rutina: la tarea o el evento que se repite, cada cuánto (días de la semana o del mes) y los días que se saltó.', 'Dart puro. Cada repetición es una actividad normal con un identificador fijo por rutina y día.'),
    'algoritmo/choques_de_rutinas.dart': ('Con qué choca una rutina (otras rutinas, por patrón, y actividades sueltas) y a qué hora cabría todos sus días.', 'Dart puro. Revisa un mes, o tres si se repite por día del mes.'),
    'comun/navegacion/flujo_de_rutinas.dart': ('Crear, cambiar y quitar rutinas: resuelve sus choques y pregunta si el cambio es solo en esta o en las que siguen.', 'Nunca bloquea: siempre se pueden dejar juntas.'),
    'pantallas/cuenta/componentes/lista_de_rutinas.dart': ('10 · Las rutinas con las tarjetas de las listas, en la cuenta y en la configuración inicial.', None),
    'comun/componentes/emoji.dart': ('0 · Los emojis de Windows (Fluent, licencia MIT) que reemplazan a los iconos de caritas, racha, logros y semana.', None),
    'comun/componentes/boton_con_relieve.dart': ('0 · El botón de toda la app (degradado suave; con relieve solo al celebrar) y sus colores.', None),
    'demostracion/escenario_de_dos_meses.dart': ('Dos meses de uso inventados para la cuenta de prueba (los exporta tool/export_two_months.dart).', None),
    'comun/componentes/calendario.dart': ('0 · El calendario del mes para elegir un día, sin salir de donde se está.', None),
    'comun/componentes/cambio_rodante.dart': ('0 · El cambio de texto que rueda hacia arriba (titulares, meses, preguntas).', None),
    'comun/componentes/expresion_de_moody.dart': ('0 · Las expresiones de Moody (pregunta, aviso, bien…).', None),
    'comun/componentes/medir_alto.dart': ('0 · Mide el alto de una pieza, para que la luz cubra el texto blanco.', None),
    'comun/navegacion/dentro_de_agenda.dart': ('7 · Lo que comparten las páginas que se abren dentro de la Agenda: la luz, el desplazamiento y el «+».', None),
    'pantallas/como_funciona/componentes/dibujos_animados.dart': ('10b · Los dibujos animados de cada sección y la introducción que se reproduce sola.', None),
    'pantallas/como_funciona/componentes/tabla_de_pilares.dart': ('10b · Los 9 pilares con todos sus valores.', None),
    'pantallas/entrada/componentes/practicas_del_tutorial.dart': ('13 · Las prácticas del tutorial: escribir, variables, nota, hora, completar y progreso.', None),
    'pantallas/listas/componentes/como_vas_en_categoria.dart': ('8 · Cómo vas en una categoría: la tarjeta que reemplazó a su página aparte.', None),
    'pantallas/moody/componentes/titular.dart': ('1 · El texto grande de Moody, que cambia como una rueda, con su botón «Ver».', None),
    'pantallas/moody/componentes/avisos.dart': ('1 · Los avisos de abajo (AV1–AV7): su tarjeta, sus botones y el carrete.', None),
    'pantallas/moody/componentes/caritas_como_dormiste.dart': ('1 · Las tres caritas de «¿Qué tal dormiste?» (R1).', None),
    'pantallas/crear/componentes/selector_de_tipo.dart': ('2 · Elegir tarea, evento o nota.', None),
    'pantallas/crear/componentes/burbuja_de_fecha_y_hora.dart': ('2 · La burbuja con el día, la hora y la duración, cada uno con su color y su ✕.', None),
    'pantallas/crear/componentes/opciones_y_circulos.dart': ('2 · Los círculos de las variables, sus opciones y la rueda de duración.', None),
    'pantallas/planificar/componentes/paso_de_la_hora.dart': ('3 · «¿A qué hora?» (H1) y las horas del evento (EV3): el día en una franja y las ruedas.', None),
    'pantallas/planificar/componentes/piezas_de_la_conversacion.dart': ('3 · Piezas de la conversación: una opción, un cambio (antes y después) y el paso a «Listo».', None),
    'pantallas/energia/componentes/grafica_de_energia.dart': ('6 · La curva de energía del día y el color de cada nivel.', None),
    'pantallas/agenda/componentes/controles_de_agenda.dart': ('7 · Título, Mes/Semana, Hoy, Listas y el «+».', None),
    'pantallas/agenda/componentes/vista_semana.dart': ('7 · La semana (AG2).', None),
    'pantallas/agenda/componentes/vista_dia.dart': ('7 · El día (AG3–AG5): la rejilla que se desplaza y lo que no tiene hora.', None),
    'pantallas/agenda/componentes/tarjeta_de_agenda.dart': ('7 · Una actividad en el mes o la semana: su color, la hora atrasada y la bolita.', None),
    'pantallas/agenda/componentes/piezas_del_detalle.dart': ('7 · Piezas del detalle: el botón y quién eligió el horario.', None),
    'pantallas/progreso/componentes/icono_brillante.dart': ('9 · El icono y la cifra que brillan en los indicadores.', None),
    'pantallas/progreso/componentes/resumen_de_calidad.dart': ('9 · Cómo se calcula la calidad de planificación (PI1).', None),
    'pantallas/progreso/componentes/tarjeta_lo_que_encontre.dart': ('9 · Una tarjeta de «Lo que encontré» (PM1–PM9) y lo que falta sin datos (PR3).', None),
    'pantallas/cuenta/componentes/tarjeta_de_la_cuenta.dart': ('10 · La cuenta: nombre, correo, sincronizar o crear la cuenta.', None),
    'pantallas/cuenta/componentes/filas_de_ajustes.dart': ('10 · Los grupos y filas de ajustes, cada una con su color.', None),
    'algoritmo/lo_que_encontre.dart': ('Los módulos de Progreso (PM1–PM9) con datos reales: horarios tuyos frente a los de Moody, franjas, prioridades, lo que se mueve, varias a la vez, sueño, marcar a tiempo, duraciones y registro.', 'Dart puro. Calla sin muestra suficiente (PR3: 2 días y 5 actividades).'),
    'pantallas/progreso/componentes/lo_que_encontre.dart': ('9 · «Lo que encontré»: las tarjetas de los módulos (PM), su carrusel, las páginas «Ver qué hacer» (RE1–RE6) y cuánto falta sin datos (PR3).', None),
    'pantallas/como_funciona/pantallas/como_funciona_moody.dart': ('10b · ¿Cómo funciona Moody? (C&A8): una sección por cada parte de la app, y su página (C&A8b) con lo que hace Moody y con qué regla.', '«¿Cómo decido?» abre aquí la sección de su paso.'),
    'pantallas/cuenta/pantallas/ajustes_de_notificaciones.dart': ('10 · Notificaciones (C&A5): recordatorio para marcar («Temporal»), avisos antes, avisos importantes e ideas de Moody.', None),
    'comun/componentes/pagina_de_lista.dart': ('8 · Piezas de Listas: la página con su luz y título (lTop), los títulos de grupo, la fila (.lr) y la lista vacía (LIS4).', None),
    'pantallas/listas/pantallas/lista_de_categoria.dart': ('8 · Una categoría (LIS2, LIS2b): la luz de su color, filtros y grupos Atrasadas, Próximas y Notas.', 'Abajo dice cómo vas en ella (como_vas_en_categoria.dart).'),
    'algoritmo/reglas_por_pilares.dart': ('Reglas del artifact con la nota por pilares: el espacio que quedó libre (P3, P3b), poca energía (EN1) y la mejor hora (AV4).', 'Dart puro. Nunca mueve nada: la persona confirma.'),
    'pantallas/energia/pantallas/poca_energia.dart': ('6 · Poca energía: EN1 (cada actividad de hoy con «Hazla hoy» o a dónde moverla, y su razón) y EN2 (confirmar).', 'Nada se mueve sin confirmar.'),
    'pantallas/cuenta/pantallas/editar_preferencias.dart': ('10 · Las preferencias que usa Moody: categorías y prioridades (C&A2), sueño (C&A3), franjas productivas y rutinas (C&A4).', 'Las abre «Cuenta y ajustes»; sueño también desde el aviso AV6.'),
    'comun/diseno/escala.dart': ('0 · Las proporciones del artifact: cada medida en px del teléfono del artifact (256 × 554) se multiplica por la escala de la pantalla real.', 'Con context.px(n). En teléfonos bajos manda el alto, así nada se amontona.'),
    'comun/diseno/superficies.dart': ('0 · Las superficies: fondo, tarjetas y relleno marcado; en claro las tarjetas son blancas y flotan.', None),
    'main.dart': ('Punto de entrada: inicia Firebase y las notificaciones, y arma la app con su tema y sus preferencias.', None),
    'algoritmo/mover_actividades.dart': ('Propone mover actividades al posponer, interrumpir o chocar; valida que el resultado no cree solapamientos.', 'Dart puro. Nunca aplica cambios: el usuario confirma.'),
    'algoritmo/espacios_libres.dart': ('Calcula los espacios libres donde cabe una tarea: disponibilidad menos rutinas, eventos y tareas agendadas, recortada a ahora y a su fecha límite.', 'Dart puro. Es la restricción dura del algoritmo: lo que no sale de aquí no se recomienda.'),
    'algoritmo/memoria_por_categoria.dart': ('Memoria del algoritmo por categoría: suma los resultados reales de las tareas y deduce márgenes, duraciones sugeridas y patrones.', 'Dart puro. Cada categoría aprende por separado y las conclusiones exigen una muestra mínima.'),
    'algoritmo/reglas_de_categorias.dart': ('Reglas de las categorías: valores iniciales, reparto automático de porcentajes para sumar 100 y límites de categorías activas.', 'Dart puro. Devuelve listas nuevas; no guarda nada.'),
    'algoritmo/gasto_de_energia.dart': ('Cálculo base de la energía: desgaste por tiempo, costo de una tarea según dificultad, ánimo y duración, y recuperación.', 'Dart puro.'),
    'algoritmo/energia_estimada.dart': ('Estima la energía disponible: punto de partida según el sueño, reporte del día, desgaste, franjas productivas, respuestas tras las tareas y descansos aprendidos.', 'Dart puro. Herramienta de planificación, no una medición médica: el reporte del usuario manda.'),
    'algoritmo/conclusiones.dart': ('Convierte la memoria en recomendaciones breves para el Perfil, cada una con los datos de los que sale.', 'Dart puro. Describe lo observado sin afirmar causas y calla si la muestra es insuficiente.'),
    'algoritmo/recomendar_al_planificar.dart': ('Entrada única del algoritmo al planificar: revisa lo pedido contra la agenda, la carga del día, la energía y la memoria, y devuelve avisos breves y hasta tres opciones viables.', 'Dart puro y determinista. Nunca aplica cambios ni propone mover un compromiso fijo.'),
    'algoritmo/aprendizaje_por_franja.dart': ('Aprendizaje por franja horaria: ajusta de forma acotada e idempotente la compatibilidad de cada categoría y la energía por hora.', 'Dart puro. Complementa a memoria_por_categoria.dart, que guarda los agregados por categoría.'),
    'algoritmo/motor_de_horarios.dart': ('Recorre los espacios libres, puntúa cada inicio posible y selecciona la mejor opción y alternativas variadas.', 'Dart puro y determinista.'),
    'algoritmo/curva_de_energia.dart': ('La energía del día con reglas fijas: empieza según «¿Cómo amaneciste?», baja hasta 5 % a la hora de dormir (a la mitad en modo Focus), resta el gasto de lo completado y suma los descansos.', 'Dart puro. Da el gasto esperado por categoría y las palabras de cada nivel (alta, buena, media, baja, muy baja).'),
    'algoritmo/nota_por_pilares.dart': ('La nota de 0 a 10 de un hueco: cada pilar da puntos fijos según una tabla, para que cada valor esté definido de antemano y se explique suma por suma.', 'El pilar 1 (disponibilidad) filtra antes y no suma. Si un pilar no aplica, da la mitad de su máximo a todas las opciones y no decide.'),
    'algoritmo/recomendar_lugar.dart': ('El algoritmo como secretaria: revisa si un horario está libre (cruces, rutina, sueño, vecinos) y, cuando hay que elegir, recomienda dónde: día, jornada y antes o después de qué; la hora la elige la persona.', 'Dart puro. Puntúa huecos libres por jornada, no inicios de 15 en 15 minutos.'),
    'algoritmo/explicar_recomendacion.dart': ('Explica cada horario con datos reales: lo que hay antes y después, la energía proyectada, la franja productiva, el historial de la categoría, la carga del día y del siguiente, el límite y el equilibrio; y en qué pierde una opción frente a la mejor.', 'Dart puro. No decide nada: traduce a palabras lo que el puntaje ya calculó.'),
    'algoritmo/indicadores_de_progreso.dart': ('Indicadores del Perfil con las actividades que los justifican: calidad de planificación, semana, mejor día, reparto, días y franjas.', 'Dart puro. Mira los últimos 30 días (se conservan 60 para comparar con los anteriores) los registros individuales.'),
    'algoritmo/nota_de_un_horario.dart': ('Función de puntuación: da de 0 a 100 a una franja según prioridad, energía, urgencia, hora deseada, satisfacción, preferencias y balance de categorías.', 'Dart puro. Los pesos están en SlotScoringWeights y deben sumar 1.'),
    'algoritmo/racha_y_logros.dart': ('Calcula la racha de constancia y los logros. Un día cuenta si se completó al menos una actividad; la racha sigue viva si la última fue ayer.', 'Dart puro. No se persiste: se deriva de las tareas y de los días archivados por la retención.'),
    'demostracion/modo_demostracion.dart': ('Modos de demostración y reloj de pruebas: cargan escenarios en memoria, sin tocar Firebase ni los datos reales.', 'Se activan con --dart-define.'),
    'demostracion/cargar_datos_de_prueba.dart': ('Carga el escenario de un mes en la cuenta designada, de forma repetible y con la sesión del propio usuario.', None),
    'demostracion/escenario_de_un_mes.dart': ('Escenario sintético y determinista de un mes de uso, para validar el algoritmo y generar el informe.', 'Las métricas que produce son sintéticas: no describen a personas reales.'),
    'demostracion/escenario_de_una_semana.dart': ('Escenario reproducible de la semana del 9 al 15 de noviembre de 2026, con todos los casos de prueba.', 'Dart puro. Los ids empiezan por week2026-: repetir la carga no duplica. La memoria la calcula la app al cargar estas tareas.'),
    'modelos/categoria.dart': ('Define las categorías de vida y la memoria estadística por categoría y por tipo de descanso.', 'Son agregados que sobreviven al borrado de los registros individuales. Task.category guarda el nombre de la categoría.'),
    'modelos/registro_diario.dart': ('Registro diario de energía y ánimo, con la fecha local como clave.', None),
    'modelos/estado_de_energia.dart': ('Nivel de energía en un instante y resultado de actualizarlo.', None),
    'modelos/actividad.dart': ('Modelo de tareas, eventos y anotaciones: horario, fecha límite, prioridad, estados de cumplimiento y su resultado real.', 'Formato compatible: los campos nuevos son opcionales y los datos antiguos se siguen leyendo.'),
    'modelos/perfil.dart': ('Perfil del usuario: categorías, sueño, franjas productivas, disponibilidad, rutinas, preferencias e historial de aprendizaje.', None),
    'comun/diseno/estallido_al_completar.dart': ('0 · El pequeño estallido al completar.', None),
    'comun/navegacion/destinos_de_animacion.dart': ('0 · Destinos de las animaciones que vuelan (el anillo de energía).', None),
    'comun/diseno/movimiento.dart': ('0 · Duraciones y curvas de las animaciones; respeta «reducir movimiento».', None),
    'pantallas/agenda/pantallas/pantalla_agenda.dart': ('7 · Agenda: mes (AG1), semana (AG2) y el día (AG3–AG5), con «Hoy» y «Listas».', None),
    'comun/navegacion/flujos.dart': ('Une las secciones: abrir el detalle (AG7), completar (AG6, MK2), no asistí (EV5), reprogramar (P1–P3), atrasadas (AT) y poca energía (EN).', 'Cada flujo decide qué pantalla de cada sección abrir y qué guardar.'),
    'pantallas/progreso/pantallas/pagina_de_indicador.dart': ('9 · Páginas de los indicadores (PI1–PI3).', None),
    'pantallas/moody/pantallas/pantalla_moody.dart': ('1 · Moody en reposo: saludo (R0), «¿Qué tal dormiste?» y la energía de inicio (R1, R2), el texto grande (R3–R9) con «Ver» y los avisos abajo (AV1–AV7).', None),
    'pantallas/listas/pantallas/pantalla_listas.dart': ('8 · Listas (LIS1): por resolver, todas, Notas, importantes, reprogramadas y cada categoría.', None),
    'pantallas/cuenta/pantallas/eliminar_cuenta.dart': ('10 · Eliminar la cuenta (C&A10): dice con tus cifras todo lo que se pierde, ofrece cerrar sesión en su lugar y solo borra con la contraseña y «Entiendo».', 'Borra la nube, el dispositivo y el usuario de Firebase; la contraseña va directo a Firebase.'),
    'pantallas/entrada/pantallas/configuracion_inicial.dart': ('13 · Configuración inicial (Q1–Q5): Moody pregunta el nombre, las prioridades, el sueño, las franjas y las rutinas.', None),
    'pantallas/progreso/pantallas/pantalla_progreso.dart': ('9 · Progreso (PR1–PR7): la calidad arriba, la racha y el cumplimiento, «Lo que encontré» y los logros.', 'Las preferencias se editan desde «Cuenta y ajustes» (sección 10).'),
    'pantallas/listas/pantallas/notas.dart': ('8 · Notas (LIS3): las cosas sin fecha ni hora (notas, y tareas o eventos sin día), con la sugerencia de planificar una.', None),
    'pantallas/listas/pantallas/todas_importantes_y_reprogramadas.dart': ('8 · Una lista rápida (importantes, reprogramadas, todas) y la lista vacía (LIS4).', None),
    'pantallas/cuenta/pantallas/pantalla_cuenta.dart': ('10 · Cuenta y ajustes (C&A1): la cuenta, Preferencias y Más; Apariencia en una ventana (C&A6).', 'La contraseña se cambia con un enlace al correo (C&A7): nunca pasa por la app.'),
    'pantallas/entrada/pantallas/puerta_de_entrada.dart': ('Entrada: decide si mostrar la bienvenida, la configuración inicial o la app.', None),
    'pantallas/principal/pantallas/pantalla_principal.dart': ('0 · El marco de la app: encabezado, luz, las tres secciones, la barra y la navegación (VS1).', 'Bloquea la barra mientras falta «¿Qué tal dormiste?» (R1).'),
    'pantallas/entrada/pantallas/tutorial.dart': ('10 · El tutorial (C&A9, T1–T5): cinco pasos con la esfera explicando cada parte.', None),
    'pantallas/progreso/pantallas/tu_racha.dart': ('9 · La página de la racha (PI2) y sus logros.', None),
    'pantallas/entrada/pantallas/bienvenida_e_inicio_de_sesion.dart': ('13 · Entrada: bienvenida (E0); crear cuenta, iniciar sesión y restablecer la contraseña a pantalla completa (E1–E3b), con cada error junto a su campo.', 'La contraseña nunca se guarda: va directo a Firebase.'),
    'servicios/guardar_ajustes.dart': ('Ajustes locales de cada sesión: nombre, energía actual, último descanso y qué tareas diarias ya se hicieron.', 'No se sincronizan.'),
    'servicios/guardar_registros_diarios.dart': ('Guarda los registros diarios de energía, uno por día local.', None),
    'servicios/vibracion.dart': ('Respuesta táctil escasa e intencional, que se puede desactivar.', None),
    'servicios/interprete_de_texto.dart': ('Interpreta el texto libre con reglas en español: título, fecha, hora, rango, duración, fecha límite y categoría sugerida.', 'No usa IA. La categoría sugerida nunca se asigna sola.'),
    'servicios/almacenamiento_en_memoria.dart': ('Almacenamiento en memoria para el modo demostración.', None),
    'servicios/estilo_de_categorias.dart': ('Color e icono de cada categoría, los mismos en el formulario, el perfil y el calendario.', 'Estático; AppController lo configura con las categorías del perfil.'),
    'servicios/cerrar_teclado.dart': ('Cierra el teclado y evita que el foco vuelva a un campo al cerrar paneles o cambiar de pantalla.', 'El teclado solo aparece con intención de escribir.'),
    'servicios/formato_de_hora.dart': ('Formatea horas en 12 o 24 horas según la preferencia del usuario.', 'Dart puro. Toda hora visible pasa por aquí.'),
    'pantallas/completar/pantallas/lista_de_atrasadas.dart': ('6 · La lista de atrasadas (AT1, AT4): se resuelven una por una y vuelve a ella.', None),
    'servicios/notificaciones_del_sistema.dart': ('Notificaciones locales: avisos exactos 10 minutos antes, aviso de lo atrasado a la mañana siguiente e historial con leídas y logros.', 'Funciona sin conexión y con la app cerrada (alarmas exactas). Solo se entregan en Android.'),
    'servicios/limpieza_de_lo_antiguo.dart': ('Decide qué registros individuales ya cumplieron los 60 días de conservación y qué debe recordar la racha de ellos.', 'Dart puro. Lo pendiente, lo no realizado y lo que aún no está en la memoria nunca se selecciona.'),
    'servicios/almacenamiento_por_cuenta.dart': ('Separa los datos por ámbito (invitado o cuenta) con un prefijo en el almacenamiento.', None),
    'servicios/sonidos.dart': ('12 · Sonidos: complete al tocar Completar o «Sí, la hice»; confirm al guardar con tu hora; accept al guardar la recomendación de Moody; notice cuando Moody pregunta por poca energía; streak con un logro o la racha.', 'Se apagan en Cuenta y ajustes › Sonidos.'),
    'servicios/guardar_actividades.dart': ('Persistencia local de las tareas, con lápidas de borrado y aviso de cambios para sincronizar.', None),
    'servicios/guardar_perfil.dart': ('Persistencia local del perfil y aviso de cambios para sincronizar.', None),
    'estado/controlador_de_la_app.dart': ('Estado de la app y casos de uso: tareas, planificación, memoria, energía, vencidas y retención.', 'Las pantallas solo hablan con este controlador; aquí no hay interfaz.'),
    'estado/preferencias_del_dispositivo.dart': ('Preferencias del dispositivo, comunes a todas las sesiones: tema, vibración y sonidos.', None),
    'estado/controlador_de_sesion.dart': ('Sesión actual: bienvenida, invitado o cuenta; crea un controlador por ámbito para que los datos nunca se mezclen.', None),
    'sincronizacion/iniciar_firebase.dart': ('Inicia Firebase. Si falla, la app sigue en modo invitado.', None),
    'sincronizacion/cuenta_de_firebase.dart': ('Identidad con Firebase Authentication: registro, inicio y cierre de sesión y recuperación de contraseña.', 'Las contraseñas nunca se guardan fuera de Firebase Authentication.'),
    'sincronizacion/guardar_en_firestore.dart': ('Lee y escribe en Firestore: tareas, perfil y registros diarios de cada usuario.', None),
    'sincronizacion/traer_datos_de_invitado.dart': ('Lleva los datos de invitado a una cuenta sin duplicar y sin borrar nada hasta verificarlo.', None),
    'sincronizacion/contrato_de_la_nube.dart': ('Contrato de la nube y de la identidad, para poder probar la sincronización sin Firebase.', None),
    'sincronizacion/sincronizar.dart': ('Sincroniza por cuenta: cola persistente, subidas que no pisan versiones más nuevas y descargas incrementales.', 'Los cambios sin conexión esperan en la cola hasta recuperar la red.'),
    'comun/diseno/tema.dart': ('0 · Lenguaje visual: colores, tipografías y el tema claro y oscuro.', None),
    'comun/navegacion/abrir_sesion_con_moody.dart': ('0 · Abrir una sesión con Moody dentro de su pantalla: el menú pasa a Moody, la esfera sube y lo demás se apaga.', 'Al cerrar vuelve a la sección de donde salió.'),
    'comun/componentes/aviso_breve.dart': ('0 · El mensaje corto de lo que acaba de pasar: lo dice el menú por un momento; los errores, una línea fina arriba.', None),
    'comun/componentes/carrete_deslizable.dart': ('0 · Tarjetas que se deslizan con el dedo como un carrete, con el alto animado.', None),
    'comun/componentes/ruedas_de_hora.dart': ('0 · Las ruedas de hora siempre a la vista (sueño y rutinas).', None),
    'pantallas/energia/pantallas/tu_energia.dart': ('6 · «Tu energía»: cuánta queda, la curva del día, en qué se fue, los descansos y cómo se calcula.', None),
    'pantallas/progreso/componentes/ventana_racha_del_dia.dart': ('9 · La ventana de la racha: aparece con lo primero que se completa en el día.', None),
    'comun/componentes/encabezado.dart': ('0 · Encabezado (VS6): energía y racha a la izquierda, título al centro, campana y cuenta a la derecha.', None),
    'comun/diseno/luz_de_fondo.dart': ('0 · La luz (VS4): la franja de color de arriba (en oscuro, un resplandor) y la luz que sube desde abajo con el color del tipo.', None),
    'comun/componentes/esfera_moody.dart': ('0 · La esfera de Moody (OR1–OR8): partículas alrededor de la hoja, en reposo, escuchando, pensando, preguntando, alerta, listo, explicando y energía.', 'Se detiene con «reducir movimiento».'),
    'comun/componentes/anillo_de_energia.dart': ('0 · El anillo de energía del encabezado y su panel.', None),
    'comun/componentes/menu_inferior.dart': ('0 · La navegación flotante: Agenda, Moody y Progreso.', None),
    'pantallas/cuenta/componentes/editor_de_categorias.dart': ('10 · Categorías y prioridades (C&A2, C&A2b).', None),
    'pantallas/completar/pantallas/hoja_como_te_fue.dart': ('6 · Completar (AG6, AG6b, MK2): la hoja con caritas, cuánto tardó y a qué hora, y el gasto de energía.', None),
    'pantallas/agenda/componentes/rejilla_del_dia.dart': ('7 · El día en una rejilla de 24 horas (AG3–AG5), con la actividad resaltada o lo sin marcar.', None),
    'pantallas/cuenta/componentes/cargar_demostracion.dart': ('10 · Cargar la semana de prueba (solo en desarrollo).', None),
    'pantallas/agenda/componentes/fila_de_actividad.dart': ('7 · Una actividad en una lista, con su hora y el círculo para completar.', None),
    'pantallas/crear/componentes/barra_de_crear.dart': ('2 · La barra (C0–C6): elegir tarea, evento o nota, escribir, ver lo que se entendió y enviar a planificar.', None),
    'pantallas/completar/pantallas/preguntas_de_moody.dart': ('6 · Preguntas de Moody: «¿La hiciste?» (MK1, AT2) y poca energía (EN1, EN2).', None),
    'pantallas/crear/componentes/variables_de_la_actividad.dart': ('2 · Las variables de la barra en círculos: fecha y hora, categoría, importancia, satisfacción y fija.', None),
    'pantallas/planificar/pantallas/conversacion.dart': ('3 · Planificar (S0, D1–D3, F1, J1, U1–U5, H1–H2, V1–V5, M1–M3, L1–L3) y 4 · Eventos (EV1–EV4): la conversación paso a paso.', 'Se puede volver atrás en cada paso; nada se guarda hasta el final. Reprogramar usa la misma conversación.'),
    'pantallas/agenda/componentes/datos_de_actividad.dart': ('7 · Piezas del detalle: la fila de datos y la vista previa de la actividad.', None),
    'pantallas/agenda/componentes/vista_mes.dart': ('7 · La cuadrícula del mes (AG1).', None),
    'pantallas/notificaciones/pantallas/pantalla_notificaciones.dart': ('11 · Panel de notificaciones (N1): «Por hacer» (atrasadas, sin marcar, próximas y avisos que llegaron) e «Ideas de Moody» (hallazgos y logros), cada una con «Marcar como leídas».', '«Por hacer» se limpia sola al resolver; las ideas no se borran.'),
    'pantallas/progreso/componentes/aviso_de_logro.dart': ('9 · La celebración de un logro, con su sonido.', None),
    'comun/componentes/sesion_con_moody.dart': ('0 · Sesión con Moody (VS2, VS3): pantalla completa con ‹, la esfera y ✕ («¿Salir? Sí»), la pregunta grande, las opciones y la actividad al fondo.', 'También las preguntas de un toque a pantalla completa (showSessionQuestion).'),
    'pantallas/planificar/pantallas/ver_por_que.dart': ('3 · «Ver por qué» (CD1, CD2, CD4) y «¿Cómo decido?» (CD3): la nota pilar por pilar y la explicación en palabras.', None),
    'comun/componentes/hojas_y_ventanas.dart': ('0 · Ventanas y hojas con el estilo de Moody.', None),
    'pantallas/cuenta/componentes/estado_de_sincronizacion.dart': ('10 · Crear cuenta, iniciar sesión, sincronizar y cerrar sesión.', None),
    'pantallas/cuenta/componentes/editor_de_sueno_y_franjas.dart': ('10 · Editores de sueño (C&A3) y franjas productivas.', None),
    'comun/componentes/hoja_de_actividades.dart': ('8 · Una lista de actividades en una hoja.', None),
    'pantallas/progreso/componentes/indicadores_principales.dart': ('9 · Piezas de Progreso: periodo, indicador principal y laterales, partículas, hallazgos y logros.', None),
    'pantallas/crear/componentes/campos_y_selectores.dart': ('2 · Los campos y sus ventanas: fecha, hora, duración y satisfacción; reglas para pasar valores entre tareas.', None),
    'pantallas/agenda/pantallas/detalle_de_actividad.dart': ('7 · Detalle de una actividad (AG7, AG7b): la hoja con tipo, hora, variables y acciones.', None),
    'comun/componentes/botones_y_tarjetas.dart': ('0 · Piezas comunes: tarjetas, botón principal, estados vacíos y etiquetas de las tareas.', None),
}

# También los condicionales: import 'a.dart' if (…) 'b.dart'.
IMPORT = re.compile(r"(?:^import\s+|\bif \([\w.]+\) )'([^']+)'", re.M)


def files():
    found = []
    for folder, _, names in os.walk(LIB):
        for name in names:
            if name.endswith('.dart') and name not in SKIP:
                found.append(os.path.relpath(os.path.join(folder, name), LIB).replace(os.sep, '/'))
    return sorted(found)


def strip_header(text):
    lines = text.split('\n')
    if lines and lines[0].startswith('// Qué hace:'):
        i = 0
        while i < len(lines) and lines[i].startswith('//'):
            i += 1
        lines = lines[i:]
    return '\n'.join(lines).lstrip('\n')


def wrap(prefix, text):
    words, out, line = text.split(), [], prefix
    for word in words:
        if len(line) + len(word) + 1 > 84 and line.strip() != prefix.strip():
            out.append(line)
            line = '//   ' + word
        else:
            line = (line + ' ' + word) if not line.endswith(': ') and line != prefix else line + word
    out.append(line)
    return out


def main():
    check = '--check' in sys.argv
    paths = files()
    sources = {}
    for path in paths:
        raw = open(os.path.join(LIB, path), encoding='utf-8', newline='').read()
        sources[path] = (raw, strip_header(raw.replace('\r\n', '\n')))
    deps = {}
    for path, (_, body) in sources.items():
        local = set()
        for target in IMPORT.findall(body):
            if target.startswith('dart:') or target.startswith('package:flutter/'):
                continue
            if target.startswith('package:'):
                if target.startswith('package:moodydo/'):
                    local.add(target[len('package:moodydo/'):])
                continue
            local.add(posixpath.normpath(posixpath.join(posixpath.dirname(path), target)))
        deps[path] = local
    used = {path: sorted(p for p, d in deps.items() if path in d) for path in paths}
    missing = [path for path in paths if path not in DOCS]
    stale = [path for path in DOCS if path not in paths]
    if missing or stale:
        print('Sin descripción:', missing, '\nDescripción sin archivo:', stale)
        return 1
    changed = 0
    changed_paths = []
    for path in paths:
        raw, body = sources[path]
        what, notes = DOCS[path]
        packages = sorted(
            t[len('package:'):].split('/')[0]
            for t in IMPORT.findall(body)
            if t.startswith('package:') and not t.startswith('package:flutter/') and not t.startswith('package:moodydo/')
        )
        header = wrap('// Qué hace: ', what)
        header += wrap('// Usado por: ', ', '.join(used[path]) or 'punto de entrada')
        external = [f'paquete {name}' for name in dict.fromkeys(packages)]
        header += wrap('// Depende de: ', ', '.join(sorted(deps[path]) + external) or 'nada del proyecto (Dart puro o solo Flutter)')
        if notes:
            header += wrap('// Notas: ', notes)
        new = '\n'.join(header) + '\n' + body
        if '\r\n' in raw:
            new = new.replace('\n', '\r\n')
        if new != raw:
            changed += 1
            changed_paths.append(path)
            if not check:
                open(os.path.join(LIB, path), 'w', encoding='utf-8', newline='').write(new)
    orphans = [p for p in paths if not used[p] and p != 'main.dart']
    print(f'{len(paths)} archivos, {changed} con cambios.', changed_paths if check else '')
    if orphans:
        print('Huérfanos (nadie los importa):', orphans)
    return 1 if check and changed else 0


sys.exit(main())

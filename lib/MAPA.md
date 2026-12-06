# Mapa del código

**La regla:** las carpetas y los archivos están en español; las clases y funciones, en inglés. Cada archivo empieza diciendo qué hace, quién lo usa y de qué depende.

## Las carpetas

| Carpeta | Qué hay |
| --- | --- |
| `pantallas/` | Lo que se ve, una carpeta por sección. Dentro, `pantallas/` son las páginas completas, sesiones y hojas, y `componentes/` son las piezas que solo usa esa sección |
| `comun/diseno/` | Colores, letra, medidas, luz de fondo y movimiento |
| `comun/componentes/` | Piezas que usan varias secciones: menú, encabezado, esfera, botones, sesión con Moody, página de lista, ruedas de hora, carrete |
| `comun/navegacion/` | Cómo se pasa de una cosa a otra: los flujos (completar, reprogramar, abrir el detalle) y abrir una sesión dentro de Moody |
| `algoritmo/` | Las decisiones. No tiene interfaz |
| `modelos/` | Los datos: actividad, perfil, categoría, registro del día |
| `servicios/` | Guardar en el teléfono, entender el texto, notificar, sonidos, vibración |
| `estado/` | Lo que la app sabe en este momento: controlador de la app, sesión y preferencias del teléfono |
| `sincronizacion/` | La nube: Firebase, subir y bajar cambios, traer datos de invitado |
| `demostracion/` | Datos de prueba |

## Quiero cambiar…

| Qué | Dónde |
| --- | --- |
| El menú de abajo | `comun/componentes/menu_inferior.dart` |
| El encabezado (energía, racha, campana) | `comun/componentes/encabezado.dart` |
| La esfera | `comun/componentes/esfera_moody.dart` |
| Las ruedas de hora y de duración | `comun/componentes/ruedas_de_hora.dart` |
| El formato de la hora (12 o 24) | `servicios/formato_de_hora.dart` |
| El calendario para elegir día | `comun/componentes/calendario.dart` |
| Lo que se abre dentro de la Agenda | `comun/navegacion/dentro_de_agenda.dart` |
| Los botones | `comun/componentes/boton_con_relieve.dart` |
| Los emojis | `comun/componentes/emoji.dart` y `assets/emoji/` |
| Registrar algo de un día pasado | `planificar/pantallas/conversacion.dart` y `registerPast` en `estado/controlador_de_la_app.dart` |
| Las rutinas | `modelos/rutina.dart`, `algoritmo/choques_de_rutinas.dart` y `comun/navegacion/flujo_de_rutinas.dart` |
| Colores y letra | `comun/diseno/tema.dart` |
| La luz de arriba | `comun/diseno/luz_de_fondo.dart` |
| El mensaje corto («Nota guardada») | `comun/componentes/aviso_breve.dart` |
| La marca de tiempo de los sonidos | `comun/navegacion/flujos.dart` y `pantallas/planificar/pantallas/conversacion.dart` |
| Los sonidos | `servicios/sonidos.dart` y `tool/make_sounds.py` |
| Qué entiende del texto | `servicios/interprete_de_texto.dart` |
| Las notificaciones del teléfono | `servicios/notificaciones_del_sistema.dart` |
| Los puntos de cada pilar | `algoritmo/nota_por_pilares.dart` |
| Dónde recomienda poner algo | `algoritmo/recomendar_lugar.dart` |
| Cómo baja la energía | `algoritmo/curva_de_energia.dart` |
| La racha y los logros | `algoritmo/racha_y_logros.dart` |

## De la propuesta de diseño al código

Cada pantalla de la propuesta de diseño (`docs/propuesta_rediseno.html`) tiene un código. Las rutas parten de `pantallas/`, salvo que se diga otra cosa.

| Sección | Códigos | Archivo |
| --- | --- | --- |
| 0 · Lenguaje visual | OR1–OR8 | `comun/componentes/esfera_moody.dart` |
| | VS1 | `principal/pantallas/pantalla_principal.dart` |
| | VS2, VS3 | `comun/componentes/sesion_con_moody.dart` |
| | VS4 | `comun/diseno/luz_de_fondo.dart` |
| | VS5 | `moody/componentes/titular.dart` |
| | VS6 | `comun/componentes/encabezado.dart` |
| 1 · Moody en reposo | R0–R9 | `moody/pantallas/pantalla_moody.dart` |
| | AV1–AV7 | los textos en `pantalla_moody.dart`; la tarjeta en `moody/componentes/avisos.dart` |
| 2 · Escribir | C0–C6 | `crear/componentes/barra_de_crear.dart` y `variables_de_la_actividad.dart` |
| 3 · Planificar y 4 · Eventos | S0, D1–D3, F1, J1, U1–U5, H1–H2, V1–V5, M1–M3, L1–L3, EV1–EV4 | `planificar/pantallas/conversacion.dart` |
| | H1, EV3 | `planificar/componentes/paso_de_la_hora.dart` |
| | CD1–CD4 | `planificar/pantallas/ver_por_que.dart` |
| | EV5 | `comun/navegacion/flujos.dart` |
| 5 · Reprogramar | P1, P3 | `comun/navegacion/flujos.dart` (regla: `algoritmo/reglas_por_pilares.dart`) |
| | P2 | `planificar/pantallas/conversacion.dart` |
| 6 · Completar | AG6, AG6b, MK2 | `completar/pantallas/hoja_como_te_fue.dart` |
| | MK1, AT2 | `completar/pantallas/preguntas_de_moody.dart` |
| | AT1, AT4 | `completar/pantallas/lista_de_atrasadas.dart` |
| | EN1, EN2 | `energia/pantallas/poca_energia.dart` |
| | Tu energía | `energia/pantallas/tu_energia.dart` |
| 7 · Agenda | AG1–AG5 | `agenda/pantallas/pantalla_agenda.dart`, con `vista_mes`, `vista_semana` y `vista_dia` en `agenda/componentes/` |
| | AG7, AG7b | `agenda/pantallas/detalle_de_actividad.dart` |
| 8 · Listas | LIS1 | `listas/pantallas/pantalla_listas.dart` |
| | LIS2, LIS2b | `listas/pantallas/lista_de_categoria.dart` |
| | Cómo vas en la categoría | `listas/componentes/como_vas_en_categoria.dart` |
| | LIS3 | `listas/pantallas/notas.dart` |
| | LIS4, Todas | `listas/pantallas/todas_importantes_y_reprogramadas.dart` |
| 9 · Progreso | PR1–PR7 | `progreso/pantallas/pantalla_progreso.dart` |
| | PM1–PM9, RE1–RE6, PR3 | `progreso/componentes/lo_que_encontre.dart` y `tarjeta_lo_que_encontre.dart` |
| | PI1, PI3 | `progreso/pantallas/pagina_de_indicador.dart` |
| | PI2 (racha y logros) | `progreso/pantallas/tu_racha.dart` |
| 10 · Cuenta | C&A1, C&A6, C&A7 | `cuenta/pantallas/pantalla_cuenta.dart` |
| | C&A2–C&A4 | `cuenta/pantallas/editar_preferencias.dart` y sus editores en `cuenta/componentes/` |
| | C&A5 | `cuenta/pantallas/ajustes_de_notificaciones.dart` |
| | C&A8, C&A8b | `como_funciona/pantallas/como_funciona_moody.dart`; dibujos y valores en `como_funciona/componentes/` |
| | C&A9 | `entrada/pantallas/tutorial.dart`; las prácticas en `entrada/componentes/` |
| | C&A10 | `cuenta/pantallas/eliminar_cuenta.dart` |
| 11 · Notificaciones | N1 | `notificaciones/pantallas/pantalla_notificaciones.dart` |
| | N2, N3 | `servicios/notificaciones_del_sistema.dart` |
| 13 · Entrada | E0–E3b | `entrada/pantallas/bienvenida_e_inicio_de_sesion.dart` |
| | Q1–Q5 | `entrada/pantallas/configuracion_inicial.dart` |

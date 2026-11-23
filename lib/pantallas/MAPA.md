# Mapa: del artifact al código

Cada carpeta corresponde a una sección del artifact de diseño (`docs/propuesta_rediseno.html`). Para encontrar una pantalla, busca su código en esta tabla. También puedes buscarlo en el código: cada archivo lo nombra en su encabezado y cada pantalla en su comentario.

La lógica que no se ve va aparte, fuera de `pantallas/`:

- `algorithm/`: el algoritmo;
- `models/`: los datos;
- `services/`: guardar, notificar e interpretar el texto;
- `state/`: el estado de la app;
- `sync/`: la nube.

## 0 · Lenguaje visual — `s00_lenguaje_visual/`

| Código | Qué es | Archivo |
| --- | --- | --- |
| Proporciones | Todas las medidas del artifact, escaladas a la pantalla | `escala.dart` |
| OR1–OR8 | La esfera y sus estados | `esfera.dart` |
| VS1 | El marco: encabezado, luz, secciones, barra y navegación | `marco.dart` |
| VS2, VS3 | La sesión a pantalla completa y cómo se cierra | `sesion.dart` |
| VS4 | La luz: la franja de arriba y la que sube desde abajo | `luz.dart` |
| VS5 | La frase que cambia con una rueda | `s01_reposo/reposo.dart` |
| VS6 | El encabezado y la racha | `encabezado.dart` |
| — | Colores y tema | `tema.dart` |
| — | Tarjetas, botones y etiquetas | `componentes.dart` |
| — | La navegación | `navegacion.dart` |

## 1 · Moody en reposo — `s01_reposo/`

| Código | Archivo |
| --- | --- |
| R0–R9 | `reposo.dart` |
| AV1–AV7 | `reposo.dart` |

## 2 · Escribir: la barra — `s02_escribir/`

| Código | Archivo |
| --- | --- |
| C0–C6 | `barra.dart` |
| Variables en círculos | `variables.dart` |
| Ventanas de fecha, hora y duración | `campos.dart` |

## 3 · Planificar una tarea — `s03_planificar/`

| Código | Archivo |
| --- | --- |
| S0, D1–D3, F1, J1, U1–U5, H1, H2, V1–V5, M1–M3, L1–L3 | `conversacion.dart` |
| CD1–CD4 | `por_que.dart` |

## 4 · Eventos

| Código | Archivo |
| --- | --- |
| EV1–EV4 | `s03_planificar/conversacion.dart`: los eventos usan la misma conversación |
| EV5 | `flujos.dart` (`MissedEventSession`) |

## 5 · Reprogramar

| Código | Archivo |
| --- | --- |
| P1, P3 | `flujos.dart` (regla de P3: `algorithm/pillar_rules.dart`) |
| P2 | `s03_planificar/conversacion.dart` |

## 6 · Marcar, sin marcar y atrasadas — `s06_marcar/`

| Código | Archivo |
| --- | --- |
| AG6, AG6b, MK2 | `completar.dart` |
| MK1, AT2 | `preguntas.dart` |
| AT1, AT4 | `atrasadas.dart` |
| EN1, EN2 | `energia.dart` (regla: `algorithm/pillar_rules.dart`) |

## 7 · Agenda — `s07_agenda/`

| Código | Archivo |
| --- | --- |
| AG1–AG5 y el «+» | `agenda.dart` |
| AG1, el mes | `mes.dart` |
| AG3–AG5, el día | `dia.dart` |
| AG7, AG7b | `detalle.dart` |

## 8 · Listas — `s08_listas/`

| Código | Archivo |
| --- | --- |
| LIS1 | `listas.dart` |
| LIS2, LIS2b | `categoria_lista.dart` (lo que Moody sabe: `categoria.dart`) |
| Piezas de las listas | `piezas.dart` |
| LIS3 | `notas.dart` |
| LIS4 | `lista_rapida.dart` |

## 9 · Progreso — `s09_progreso/`

| Código | Archivo |
| --- | --- |
| PR1–PR7 | `progreso.dart` y `partes.dart` |
| PM1–PM9, RE1–RE6, PR3 | `modulos.dart` (cálculo: `algorithm/progress_modules.dart`) |
| PI1–PI3 | `indicadores.dart` y `racha.dart` |

## 10 · Cuenta y ajustes — `s10_cuenta/`

| Código | Archivo |
| --- | --- |
| C&A1, C&A6, C&A7 | `cuenta.dart` |
| C&A2–C&A4 (preferencias) | `preferencias.dart` |
| C&A5 | `notificaciones.dart` |
| C&A2, C&A2b | `categorias.dart` |
| C&A3 y franjas | `editores.dart` |
| C&A4 | `rutinas.dart` |
| C&A8, C&A8b | `como_funciona_moody.dart` (el recorrido animado: `como_funciona.dart`) |
| C&A9 | `tutorial.dart` |
| C&A10 (eliminar la cuenta) | `eliminar_cuenta.dart` (borrar: `state/session_controller.dart`) |
| 13 · E0–E3b (bienvenida y cuenta) | `bienvenida.dart` |
| 13 · Q1–Q5 (configuración inicial) | `configuracion_inicial.dart` |
| Decidir qué mostrar al abrir | `entrada.dart` |

## 11 · Notificaciones — `s11_notificaciones/`

| Código | Archivo |
| --- | --- |
| N1 | `panel.dart` |
| N2, N3 | `services/notification_service.dart` |

## 12 · Identidad — `s12_identidad/`

| Qué | Dónde |
| --- | --- |
| Sonidos | `sonidos.dart`: cuándo suena cada uno |
| Icono | `tool/make_icon.py` |
| Archivos de sonido | `tool/make_sounds.py` |

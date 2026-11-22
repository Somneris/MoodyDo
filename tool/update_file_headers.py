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
    'main.dart': ('Punto de entrada: inicia Firebase y las notificaciones, y arma la app con su tema y sus preferencias.', None),
    'algorithm/agenda_replanner.dart': ('Propone mover actividades al posponer, interrumpir o chocar; valida que el resultado no cree solapamientos.', 'Dart puro. Nunca aplica cambios: el usuario confirma.'),
    'algorithm/available_slot_generator.dart': ('Calcula los espacios libres donde cabe una tarea: disponibilidad menos rutinas, eventos y tareas agendadas, recortada a ahora y a su fecha límite.', 'Dart puro. Es la restricción dura del algoritmo: lo que no sale de aquí no se recomienda.'),
    'algorithm/category_memory.dart': ('Memoria del algoritmo por categoría: suma los resultados reales de las tareas y deduce márgenes, duraciones sugeridas y patrones.', 'Dart puro. Cada categoría aprende por separado y las conclusiones exigen una muestra mínima.'),
    'algorithm/category_rules.dart': ('Reglas de las categorías: valores iniciales, reparto automático de porcentajes para sumar 100 y límites de categorías activas.', 'Dart puro. Devuelve listas nuevas; no guarda nada.'),
    'algorithm/energy_calculator.dart': ('Cálculo base de la energía: desgaste por tiempo, costo de una tarea según dificultad, ánimo y duración, y recuperación.', 'Dart puro.'),
    'algorithm/energy_estimator.dart': ('Estima la energía disponible: punto de partida según el sueño, reporte del día, desgaste, franjas productivas, respuestas tras las tareas y descansos aprendidos.', 'Dart puro. Herramienta de planificación, no una medición médica: el reporte del usuario manda.'),
    'algorithm/insights.dart': ('Convierte la memoria en recomendaciones breves para el Perfil, cada una con los datos de los que sale.', 'Dart puro. Describe lo observado sin afirmar causas y calla si la muestra es insuficiente.'),
    'algorithm/plan_advisor.dart': ('Entrada única del algoritmo al planificar: revisa lo pedido contra la agenda, la carga del día, la energía y la memoria, y devuelve avisos breves y hasta tres opciones viables.', 'Dart puro y determinista. Nunca aplica cambios ni propone mover un compromiso fijo.'),
    'algorithm/profile_learning.dart': ('Aprendizaje por franja horaria: ajusta de forma acotada e idempotente la compatibilidad de cada categoría y la energía por hora.', 'Dart puro. Complementa a category_memory.dart, que guarda los agregados por categoría.'),
    'algorithm/schedule_recommendation_engine.dart': ('Recorre los espacios libres, puntúa cada inicio posible y selecciona la mejor opción y alternativas variadas.', 'Dart puro y determinista.'),
    'algorithm/day_summary.dart': ('Resume el día para el Home: libre, ocupado (5 actividades o 6 h), lo próximo o todo hecho, y el tono que colorea el aura de la hoja.', 'Dart puro. Rojo con 2 atrasadas o energía < 25; naranja con día ocupado, 1 atrasada o energía < 40; verde con la mitad hecha.'),
    'algorithm/energy_curve.dart': ('La energía del día con reglas fijas: empieza según «¿Cómo amaneciste?», baja hasta 5 % a la hora de dormir (a la mitad en modo Focus), resta el gasto de lo completado y suma los descansos.', 'Dart puro. Da el gasto esperado por categoría y las palabras de cada nivel (alta, buena, media, baja, muy baja).'),
    'algorithm/pillar_scorer.dart': ('La nota de 0 a 10 de un hueco: cada pilar da puntos fijos según una tabla, para que cada valor esté definido de antemano y se explique suma por suma.', 'El pilar 1 (disponibilidad) filtra antes y no suma. Si un pilar no aplica, da la mitad de su máximo a todas las opciones y no decide.'),
    'algorithm/placement_advisor.dart': ('El algoritmo como secretaria: revisa si un horario está libre (cruces, rutina, sueño, vecinos) y, cuando hay que elegir, recomienda dónde: día, jornada y antes o después de qué; la hora la elige la persona.', 'Dart puro. Puntúa huecos libres por jornada, no inicios de 15 en 15 minutos.'),
    'algorithm/plan_explainer.dart': ('Explica cada horario con datos reales: lo que hay antes y después, la energía proyectada, la franja productiva, el historial de la categoría, la carga del día y del siguiente, el límite y el equilibrio; y en qué pierde una opción frente a la mejor.', 'Dart puro. No decide nada: traduce a palabras lo que el puntaje ya calculó.'),
    'algorithm/algorithm_topics.dart': ('Textos de cada parte del algoritmo (planificación, porqué, energía, calidad, recomendaciones, memoria, origen y vencidas): qué hace, su regla y cómo comprobarlo.', 'Las cifras salen de las constantes reales del código.'),
    'algorithm/profile_indicators.dart': ('Indicadores del Perfil con las actividades que los justifican: calidad de planificación, semana, mejor día, reparto, días y franjas.', 'Dart puro. Mira los últimos 30 días (se conservan 60 para comparar con los anteriores) los registros individuales.'),
    'algorithm/slot_scorer.dart': ('Función de puntuación: da de 0 a 100 a una franja según prioridad, energía, urgencia, hora deseada, satisfacción, preferencias y balance de categorías.', 'Dart puro. Los pesos están en SlotScoringWeights y deben sumar 1.'),
    'algorithm/streak_calculator.dart': ('Calcula la racha de constancia y los logros. Un día cuenta si se completó al menos una actividad; la racha sigue viva si la última fue ayer.', 'Dart puro. No se persiste: se deriva de las tareas y de los días archivados por la retención.'),
    'demo/demo_mode.dart': ('Modos de demostración y reloj de pruebas: cargan escenarios en memoria, sin tocar Firebase ni los datos reales.', 'Se activan con --dart-define.'),
    'demo/demo_seeder.dart': ('Carga el escenario de un mes en la cuenta designada, de forma repetible y con la sesión del propio usuario.', None),
    'demo/month_scenario.dart': ('Escenario sintético y determinista de un mes de uso, para validar el algoritmo y generar el informe.', 'Las métricas que produce son sintéticas: no describen a personas reales.'),
    'demo/week_scenario.dart': ('Escenario reproducible de la semana del 9 al 15 de noviembre de 2026, con todos los casos de prueba.', 'Dart puro. Los ids empiezan por week2026-: repetir la carga no duplica. La memoria la calcula la app al cargar estas tareas.'),
    'models/category.dart': ('Define las categorías de vida y la memoria estadística por categoría y por tipo de descanso.', 'Son agregados que sobreviven al borrado de los registros individuales. Task.category guarda el nombre de la categoría.'),
    'models/daily_log.dart': ('Registro diario de energía y ánimo, con la fecha local como clave.', None),
    'models/energy_state.dart': ('Nivel de energía en un instante y resultado de actualizarlo.', None),
    'models/task.dart': ('Modelo de tareas, eventos y anotaciones: horario, fecha límite, prioridad, estados de cumplimiento y su resultado real.', 'Formato compatible: los campos nuevos son opcionales y los datos antiguos se siguen leyendo.'),
    'models/user_profile.dart': ('Perfil del usuario: categorías, sueño, franjas productivas, disponibilidad, rutinas, preferencias e historial de aprendizaje.', None),
    'motion/completion_burst.dart': ('Animación breve al completar: un anillo verde y unas chispas salen del punto tocado.', 'Con "reducir movimiento" no se muestra.'),
    'motion/fly_to_target.dart': ('Anima una tarea recién guardada hacia su destino real: calendario, hoy o pendientes.', 'Solo se lanza tras un guardado exitoso.'),
    'motion/motion.dart': ('Reloj de las animaciones ambientales y el interruptor para desactivarlas.', None),
    'screens/calendar_screen.dart': ('Agenda: el mes o la semana con «Hoy» y «Listas» y, al tocar un día, su línea de tiempo con las rutinas editables.', 'Tocar un espacio vacío crea a esa hora. «Ver» desde el reposo abre el día y resalta la actividad.'),
    'screens/category_detail_screen.dart': ('Detalle de una categoría: lo que se quiere dedicarle frente a lo que muestra la memoria, recomendaciones y actividades por semana.', 'Las métricas salen de la memoria agregada; la lista solo muestra los registros conservados.'),
    'screens/flows.dart': ('Flujos de interacción: planificar con la esfera, reprogramar, completar, vencidas, energía baja y descansos.', 'Coordina diálogos y mensajes; las reglas viven en AppController y en el algoritmo.'),
    'screens/indicator_pages.dart': ('Página completa de un indicador del Perfil (calidad, racha, semana): cabecera grande con su icono animado y la cifra, la explicación en palabras y las actividades que la justifican.', 'También el icono que flota con su halo (la racha activa brilla como una llama) y la cifra con brillo.'),
    'screens/home_screen.dart': ('Moody en reposo: la esfera, el saludo al abrir, el texto grande con lo más importante de ahora, su botón «Ver» y, abajo, el carrusel de avisos.', 'El texto grande sigue un orden de prioridad fijo y cambia con una rueda. Los avisos van anclados abajo, cerca del pulgar.'),
    'screens/lists_screen.dart': ('Listas: lo que necesita atención arriba (por resolver), Notas (cosas sin fecha), Importantes, Reprogramadas y cada categoría.', None),
    'screens/onboarding_screen.dart': ('Configuración inicial: nombre, categorías con porcentajes exactos, sueño, rendimiento y rutinas; luego la preparación del perfil y el tutorial.', 'Al repetirla se conservan el historial y la memoria. Avisa si una franja de rendimiento cae en el sueño.'),
    'screens/profile_screen.dart': ('Progreso: el triángulo de indicadores (calidad arriba; racha y cumplimiento de la semana o de 30 días abajo), lo que conviene mejorar, los logros, las gráficas plegadas y las preferencias. La cuenta va en «Cuenta y ajustes».', 'Cada indicador abre su página completa con las actividades que lo justifican.'),
    'screens/notes_screen.dart': ('Notas con su fecha de creación; se crean aquí o desde el selector de tipo de la barra.', 'Se abre desde los accesos rápidos del Home. Abrir una nota permite planificarla o eliminarla.'),
    'screens/quick_lists_screen.dart': ('Accesos rápidos del Home: Importantes, por nivel de prioridad, y Reprogramadas, con el horario original frente al nuevo.', 'Cada lista explica para qué sirve el dato; tocar una actividad abre su detalle con sus acciones.'),
    'screens/algorithm_tour_screen.dart': ('«¿Cómo funcionas?»: presentación animada del algoritmo: qué busca, qué tipo es y por qué, su árbol de flujo, restricciones, la fórmula con los pesos reales, qué aprende y cómo probarlo.', 'Se abre desde Preferencias del Perfil y desde Ajustes.'),
    'screens/settings_screen.dart': ('«Cuenta y ajustes»: la cuenta, las preferencias que usa Moody (categorías, sueño, franjas, rutinas, apariencia, sonidos) y «Más» (cómo funciona, tutorial, contraseña, cerrar sesión).', 'Se abre con el avatar del encabezado. Apariencia es una ventana. La contraseña se cambia con un enlace al correo: nunca pasa por la app.'),
    'screens/session_gate.dart': ('Decide qué mostrar según la sesión: bienvenida, cuestionario o la app.', None),
    'screens/shell_screen.dart': ('Contenedor principal: fondo, encabezado, páginas, barra de creación flotante y navegación inferior.', 'La sección activa tiene una sola fuente de verdad para que el encabezado no rebote al saltar de página.'),
    'screens/tutorial_screen.dart': ('Tutorial visual e interactivo: barra de entrada, fechas resaltadas, tipos, variables, energía y cómo decide el algoritmo.', 'Usa los pesos reales del puntaje. Sin movimiento, cada ejemplo queda en su estado final.'),
    'screens/streak_screen.dart': ('Racha y logros: número grande de días seguidos, el mejor día con sus actividades y los logros como hitos; cada logro explica cómo conseguirlo, cuánto falta y cuándo se consiguió.', 'Se abre desde la racha del encabezado, del Perfil o de la celebración de un logro.'),
    'screens/welcome_screen.dart': ('Bienvenida: iniciar sesión, crear cuenta o continuar como invitado.', 'Las contraseñas solo pasan por Firebase Authentication.'),
    'services/app_settings_repository.dart': ('Ajustes locales de cada sesión: nombre, energía actual, último descanso y qué tareas diarias ya se hicieron.', 'No se sincronizan.'),
    'services/daily_log_repository.dart': ('Guarda los registros diarios de energía, uno por día local.', None),
    'services/haptics.dart': ('Respuesta táctil escasa e intencional, que se puede desactivar.', None),
    'services/input_interpreter_service.dart': ('Interpreta el texto libre con reglas en español: título, fecha, hora, rango, duración, fecha límite y categoría sugerida.', 'No usa IA. La categoría sugerida nunca se asigna sola.'),
    'services/memory_storage.dart': ('Almacenamiento en memoria para el modo demostración.', None),
    'services/category_style.dart': ('Color e icono de cada categoría, los mismos en el formulario, el perfil y el calendario.', 'Estático; AppController lo configura con las categorías del perfil.'),
    'services/keyboard_guard.dart': ('Cierra el teclado y evita que el foco vuelva a un campo al cerrar paneles o cambiar de pantalla.', 'El teclado solo aparece con intención de escribir.'),
    'services/time_format.dart': ('Formatea horas en 12 o 24 horas según la preferencia del usuario.', 'Dart puro. Toda hora visible pasa por aquí.'),
    'services/notification_service.dart': ('Notificaciones locales: avisos exactos 10 minutos antes, aviso de lo atrasado a la mañana siguiente e historial con leídas y logros.', 'Funciona sin conexión y con la app cerrada (alarmas exactas). Solo se entregan en Android.'),
    'services/retention_service.dart': ('Decide qué registros individuales ya cumplieron los 60 días de conservación y qué debe recordar la racha de ellos.', 'Dart puro. Lo pendiente, lo no realizado y lo que aún no está en la memoria nunca se selecciona.'),
    'services/scoped_storage.dart': ('Separa los datos por ámbito (invitado o cuenta) con un prefijo en el almacenamiento.', None),
    'services/sound_service.dart': ('Reproduce los sonidos breves de las acciones importantes y permite silenciarlos.', 'Si el audio falla la app sigue funcionando. Las pruebas sustituyen el reproductor.'),
    'services/task_repository.dart': ('Persistencia local de las tareas, con lápidas de borrado y aviso de cambios para sincronizar.', None),
    'services/user_profile_repository.dart': ('Persistencia local del perfil y aviso de cambios para sincronizar.', None),
    'state/app_controller.dart': ('Estado de la app y casos de uso: tareas, planificación, memoria, energía, vencidas y retención.', 'Las pantallas solo hablan con este controlador; aquí no hay interfaz.'),
    'state/device_preferences.dart': ('Preferencias del dispositivo, comunes a todas las sesiones: tema, vibración y sonidos.', None),
    'state/session_controller.dart': ('Sesión actual: bienvenida, invitado o cuenta; crea un controlador por ámbito para que los datos nunca se mezclen.', None),
    'sync/firebase_bootstrap.dart': ('Inicia Firebase. Si falla, la app sigue en modo invitado.', None),
    'sync/firebase_identity_service.dart': ('Identidad con Firebase Authentication: registro, inicio y cierre de sesión y recuperación de contraseña.', 'Las contraseñas nunca se guardan fuera de Firebase Authentication.'),
    'sync/firestore_remote_store.dart': ('Lee y escribe en Firestore: tareas, perfil y registros diarios de cada usuario.', None),
    'sync/guest_migration.dart': ('Lleva los datos de invitado a una cuenta sin duplicar y sin borrar nada hasta verificarlo.', None),
    'sync/remote_store.dart': ('Contrato de la nube y de la identidad, para poder probar la sincronización sin Firebase.', None),
    'sync/sync_service.dart': ('Sincroniza por cuenta: cola persistente, subidas que no pisan versiones más nuevas y descargas incrementales.', 'Los cambios sin conexión esperan en la cola hasta recuperar la red.'),
    'theme/app_theme.dart': ('Sistema visual: colores, tipografía, superficies y tema claro y oscuro.', None),
    'widgets/ambient_background.dart': ('Fondo con luces muy tenues azul y verde, con degradados que se mueven despacio.', 'Sin shaders. Se pausa fuera de pantalla, en segundo plano y con reducir movimiento.'),
    'widgets/app_header.dart': ('Encabezado fijo: energía y racha juntas a la izquierda, el título de la sección centrado y la campana y el perfil a la derecha.', 'Va sobre la franja de color, así que su texto es blanco en los dos temas.'),
    'widgets/light_stage.dart': ('La luz de cada pantalla: una franja de color arriba (en oscuro, un resplandor) y, al escribir, una luz que sube desde abajo.', 'Una sola luz principal por pantalla. Los colores cambian en 0,8 s.'),
    'widgets/moody_orb.dart': ('La esfera de Moody: partículas en ondas que giran en 3D alrededor de una hoja que flota, con una luz que la recorre.', 'Ocho estados (reposo, escuchando, pensando, preguntando, alerta, listo, explicando, energía) cambian velocidad, ondas, brillo y color. Sin shaders; se detiene con «reducir movimiento».'),
    'widgets/energy_ring.dart': ('Anillo de energía del encabezado: se llena con el color de la escala, brilla en modo Focus y anima el gasto al completar (crece, brilla y baja); también la ficha de gasto que vuela hasta él.', None),
    'widgets/bottom_nav.dart': ('Navegación inferior flotante: Agenda, Moody y Progreso.', None),
    'widgets/category_share_editor.dart': ('Editor de categorías: porcentajes exactos con su total, barra de distribución, color e icono, añadir y quitar.', 'No guarda nada; avisa de cada cambio.'),
    'widgets/completion_dialog.dart': ('Ventana de completar: tres caritas que flotan, la rueda del tiempo real (empieza en «No sé») y «Terminada» con el gasto en palabras.', 'La carita es la satisfacción real y multiplica el gasto; con «No sé» el tiempo no se registra.'),
    'widgets/daily_check_in.dart': ('«¿Cómo amaneciste?»: tres caritas que fijan la energía con que empieza el día (100, 85 o 70 %).', 'Es la única pregunta de energía del día y se puede omitir.'),
    'widgets/day_timeline.dart': ('Dibuja un día de dos formas: la línea del Home (una línea con un punto por actividad, la hora dentro de la tarjeta y huecos mínimos) y la rejilla compacta del Calendario.', 'Crear pide mantener presionado un espacio libre; un toque simple solo abre.'),
    'widgets/demo_seed_section.dart': ('Sección de Perfil para cargar la demostración en la cuenta designada.', None),
    'widgets/home_components.dart': ('Tarjeta simple de una tarea o evento y su control para completarla.', None),
    'widgets/input_bar.dart': ('Barra flotante de creación: tipo (tarea, evento o nota), texto con fecha y hora resaltadas, vista previa y envío al algoritmo.', 'Las expresiones resaltadas y su vista previa están sincronizadas: quitar una quita la otra.'),
    'widgets/leaf_logo.dart': ('Hoja de la marca, dibujada con código.', None),
    'widgets/moody_dialogs.dart': ('Diálogos breves: qué pasó con una atrasada, bajar el ritmo cerca de dormir, la escala de color de la energía y el panel de energía (curva del día, modo Focus, cuánto baja por hora, lo gastado hoy y descansos).', 'Solo preguntan o informan; flows.dart aplica el resultado.'),
    'widgets/field_circles.dart': ('Variables de la barra como círculos pequeños: cuándo, categoría, prioridad y cómo te sientes; aparte y en gris, energía, duración y (eventos) si se mueve. Al elegir queda el icono en su color; la fecha, la hora y la duración muestran texto.', 'Las opciones se despliegan debajo en una fila desplazable; la duración usa una rueda con una X para borrar.'),
    'widgets/plan_conversation.dart': ('Planificar como una conversación: revisa la agenda, pregunta lo justo (día, jornada, si se puede mover, qué hacer si se cruza algo) y muestra en un mini calendario dónde ubicarlo; la hora la elige la persona.', 'Se puede volver atrás en cada paso; nada se guarda hasta el final. Reprogramar usa la misma conversación.'),
    'widgets/plan_cards.dart': ('Piezas de la planificación: la tarjeta de vista previa (igual a la guardada), la fila de prioridad, categoría y satisfacción, los hechos con iconos, las barras del puntaje, la línea del día animada y el mes compacto para elegir día.', 'Solo presentan lo que calcularon el asesor y el explicador.'),
    'widgets/moody_badge.dart': ('Insignia «Moody» (hojita y texto) que marca lo propio del algoritmo y, al tocarla, explica cómo funciona esa parte.', 'Lo complementario (intérprete, notificaciones, racha) no la lleva.'),
    'widgets/month_agenda.dart': ('Mes en semanas continuas con tarjetas pequeñas por día: eventos azules, tareas verdes y rutinas grises.', 'Muestra solo parte del título y la hora de inicio; tocar un día lo abre.'),
    'widgets/moody_leaf.dart': ('La hoja viva de MoodyDo: cambia de aura según el estado (azul, verde, naranja, rojo), gira sus aros mientras planifica y puede transformarse en el icono de lo que dice.', 'Solo trazos y degradados, sin shaders ni desenfoque, para verse igual en cualquier GPU.'),
    'widgets/notifications_panel.dart': ('Panel lateral de notificaciones: próximos avisos e historial (avisos, atrasos y logros) con marcar leídas y limpiar.', 'Tocar un aviso abre su actividad.'),
    'widgets/achievement_celebration.dart': ('Aviso destacado y animado de un logro recién desbloqueado, con Cerrar y Ver logros.', 'No bloquea la pantalla.'),
    'widgets/session_scaffold.dart': ('Una sesión con Moody a pantalla completa: arriba ‹, la esfera y ✕ (que pide confirmar), la pregunta sobre la franja de color, el contenido y, al fondo, la tarjeta de la actividad que se está trabajando.', 'Los botones de decisión van abajo, cerca del pulgar.'),
    'widgets/why_sheet.dart': ('«Ver por qué» y «¿Cómo decido?»: la tarjeta de cada lugar con su nota, la hoja con la suma pilar por pilar (y cuánto le falta a otra opción frente a la recomendada) y la explicación en palabras.', None),
    'widgets/sheets.dart': ('Marco común de los diálogos y hojas de la app.', None),
    'widgets/sync_section.dart': ('Estado de la sincronización y acciones de la cuenta: entrar, crear cuenta y cerrar sesión.', 'Antes de cerrar sesión intenta enviar lo pendiente.'),
    'widgets/preference_editors.dart': ('Editores compartidos de sueño y momentos de rendimiento, y el aviso cuando una franja cae en el sueño.', 'Los usan la configuración inicial y el Perfil.'),
    'widgets/activity_list_sheet.dart': ('Hoja con las actividades que justifican una cifra, agrupadas en secciones.', 'Tocar una actividad abre su detalle.'),
    'widgets/progress_parts.dart': ('Las piezas de Progreso: el triángulo de indicadores (la calidad arriba con su carita y su veredicto; la racha y el cumplimiento abajo, con brillo y partículas), los hallazgos «Mejorar» en un carrusel y la tarjeta de logros que felicita.', None),
    'widgets/routine_editor.dart': ('Tarjetas compactas de rutinas y disponibilidad, con su panel de edición.', 'Sin horas preasignadas: hay que elegirlas para poder guardar.'),
    'widgets/task_fields.dart': ('Variables de una actividad en una fila fija (fecha, hora, duración, prioridad, etc.), categorías con color e icono, satisfacción visual y ventanas pequeñas de selección.', 'Lo usan la barra de creación y el detalle.'),
    'widgets/task_sheets.dart': ('Detalle de una tarea, evento o nota con el mismo aspecto que la barra: título centrado, círculos editables y quién eligió el horario (MoodyDo con su porqué, o la persona con lo que MoodyDo propondría).', 'Con cambios aparecen Guardar y Deshacer cambios; devuelve la acción a flows.dart.'),
    'widgets/ui_kit.dart': ('Componentes base: tarjeta, botón principal con relieve, chips, estados vacíos y etiquetas de los datos.', None),
}

IMPORT = re.compile(r"^import\s+'([^']+)'", re.M)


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

# El algoritmo de MoodyDo

Este documento explica cómo decide MoodyDo dónde ubicar una actividad. Cubre:

- qué tipo de algoritmo es;
- por qué se eligió ese diseño, a partir del anteproyecto;
- cómo funciona cada parte del flujo, con ejemplos.

No contiene código. Los números que aparecen son los que usa la aplicación. Los puntajes del caso completo se redondearon para que se lean con facilidad.

---

## 1. Qué tipo de algoritmo es

MoodyDo usa un **sistema de recomendación heurístico de puntuación ponderada con restricciones**. Cada parte del nombre dice algo:

| Rasgo | Qué significa en MoodyDo |
| --- | --- |
| **Sistema de recomendación** | Propone hasta tres horarios y la persona elige. Nunca mueve ni agenda nada por su cuenta. |
| **Heurístico** | Busca una solución buena, rápida y razonable, no la óptima teórica. Organizar una semana es un problema combinatorio, y además la «mejor» agenda depende de preferencias que cambian de un día para otro. |
| **Restricciones duras** | Primero descarta lo imposible: horas de sueño, rutinas, otros compromisos, el pasado, después de la fecha límite. Lo que no cabe no se ofrece, por bueno que parezca. |
| **Puntuación ponderada (multicriterio)** | Cada horario posible recibe una nota de 0 a 100 que combina siete criterios con pesos distintos. |
| **Aprendizaje estadístico acotado** | Recuerda promedios y conteos por categoría: cuánto tarda de verdad, cuánto se reprograma, en qué franjas cumple. No entrena un modelo ni usa servicios externos. |
| **Determinista y explicable** | Con los mismos datos da siempre la misma respuesta, y cada recomendación se puede justificar con sus datos. |

### Por qué no es aprendizaje automático

El anteproyecto menciona el aprendizaje automático como horizonte. Para este prototipo se eligió no usarlo, por cuatro razones:

1. **Pocos datos por persona.** Un modelo necesita cientos de ejemplos de cada usuario. En las primeras semanas no los hay, y sin ellos recomendaría peor que una regla sensata.
2. **Explicabilidad.** Si la aplicación propone las 4:00 p. m., debe poder decir por qué. Un modelo entrenado no explica sus decisiones con la misma claridad.
3. **El costo de un error.** Una mala recomendación de música se ignora. Una mala recomendación de agenda hace llegar tarde a algo. Las restricciones duras garantizan que eso no ocurra.
4. **Privacidad y funcionamiento sin conexión.** Todo se calcula en el teléfono, sin enviar datos personales a ningún servicio.

El aprendizaje que sí ocurre es estadístico. Si los estudios de una persona duran más de lo que estima, la aplicación lo nota y deja más margen. Es el tipo de adaptación que la persona puede entender y comprobar.

---

## 2. Justificación a partir del anteproyecto

El anteproyecto («Algoritmo de Planificación») fija qué debía cumplir el algoritmo. Esta es la relación entre lo que pide y lo que hace MoodyDo:

| El anteproyecto pide | Cómo se cumple |
| --- | --- |
| **Objetivo general:** un algoritmo de recomendación dentro de un prototipo Android para planificar agendas de forma dinámica. | La aplicación Android propone horarios y se adapta: cuando algo cambia, vuelve a calcular con la agenda del momento. |
| **Alcance:** ponderar prioridad, duración estimada, energía y disponibilidad real, «además de otros factores relevantes». | Prioridad, energía y urgencia son los criterios de más peso. La duración y la disponibilidad entran como restricciones. Se añadieron la satisfacción, la hora deseada, las preferencias y el equilibrio entre categorías. |
| **Alcance:** ofrecer **hasta tres alternativas** de agendamiento. | El asesor nunca muestra más de tres opciones. |
| **Alcance:** reprogramar de forma inteligente ante imprevistos. | Si algo choca o se atrasa, propone alternativas viables y explica por qué. |
| **§5.4 Modelado (CRISP-DM):** «la lógica inicial del algoritmo mediante un **modelo heurístico basado en reglas de priorización**», al que luego se suman ideas de los sistemas de recomendación sensibles al contexto. | Es exactamente el diseño: reglas de priorización (los pesos), más el contexto de la persona (energía, franjas productivas, historial por categoría). |
| **§5.4 Comprensión de los datos:** escalas numéricas para energía y satisfacción. | La energía va de 0 a 100 %. La satisfacción tiene tres niveles (la disfruto, neutral, me cuesta). La prioridad, tres (alta, media, baja). |
| **§5.4 Preparación de los datos:** limpiar y normalizar lo que ingresa la persona. | El intérprete convierte la frase en datos consistentes y la validación pide lo que falta antes de planificar. |
| **§5.4 Evaluación:** verificar que las recomendaciones reducen los conflictos de agenda. | Las pruebas automáticas recorren un mes completo de uso y comprueban que ninguna recomendación choca con otra actividad, con el sueño o con una rutina. |
| **Restricción:** sin análisis clínico; las variables dependen de la autopercepción. | La energía es una estimación para planificar y lo que la persona dice siempre manda sobre ella. |
| **Supuesto:** la persona está dispuesta a recibir recomendaciones. | Por eso se recomienda y no se impone: la última palabra siempre la tiene la persona. |
| **Restricción:** interfaz minimalista. | Toda la complejidad queda dentro del algoritmo. La persona solo ve una frase, unas opciones y su porqué. |

El anteproyecto también nombra la **optimización multiobjetivo** (equilibrar urgencia con importancia y productividad con bienestar). La puntuación ponderada es la forma más simple y explicable de hacerlo: cada objetivo es un criterio y su peso dice cuánto importa frente a los demás.

---

## 3. El flujo, paso a paso

Cuando alguien escribe una actividad, MoodyDo hace lo siguiente:

1. **Interpretar** el texto.
2. **Validar** que haya lo necesario.
3. **Calcular los espacios libres**, con las restricciones duras.
4. **Puntuar** cada espacio.
5. **Asesorar:** elegir hasta tres opciones y explicarlas.
6. **La persona elige** y se guarda.
7. **Aprender** cuando la actividad termina.

Cada paso se explica a continuación con un ejemplo. La persona del ejemplo es Laura, estudiante:

- **Sueño:** duerme de 11:00 p. m. a 6:30 a. m.
- **Franja productiva:** la mañana (8:00 a 12:00).
- **Rutina:** almuerzo de lunes a viernes de 12:00 a 1:00 p. m.

### 3.1 Interpretación del texto

**Qué hace.** Lee la frase en español y separa el título de la fecha, la hora, el rango, la duración y la fecha límite. Quita muletillas como «tengo que» o «quiero». Lo que no se dijo no se inventa.

**Ejemplo.** Laura escribe «Tengo que estudiar cálculo mañana a las 9 durante 2 horas».

| Dato | Valor |
| --- | --- |
| Título | Estudiar cálculo |
| Fecha | mañana |
| Hora | 9:00 a. m. |
| Duración | 2 horas |

Mientras escribe, «mañana», «a las 9» y «durante 2 horas» se resaltan en el texto y aparecen como etiquetas en la vista previa. Si quita una etiqueta, la expresión desaparece del texto, y al revés.

**Horas sin mañana ni tarde.** Si escribe «hoy a las 9» a las 2:00 p. m., ya pasaron las 9 de la mañana pero no las 9 de la noche, así que se entiende **9:00 p. m.** Si lo escribe a las 7:00 a. m., se entiende 9:00 a. m. Cuando la persona dice «de la mañana» o «a. m.», se respeta siempre.

**Qué ya no hace.** Antes adivinaba la categoría por las palabras. Se quitó porque se equivocaba con frecuencia («estudiar para la reunión» no es Estudio) y la persona tenía que corregirla. Ahora la categoría siempre la elige la persona, de una fila con colores e iconos.

### 3.2 Validación

**Qué hace.** Antes de planificar comprueba que estén la **categoría**, la **prioridad** y la **satisfacción**. Si falta algo, lo pide en una línea, sin borrar el texto.

La **duración de una tarea es opcional y no se inventa**. Muchas veces no se sabe cuánto tomará algo, y poner 60 minutos por defecto daba bloques falsos en el calendario.

- **Si la persona pidió una hora** («a las 9»), la tarea se guarda a esa hora y sin duración. En el día aparece como un recuadro en ese momento.
- **Si no pidió hora**, para buscar un hueco hace falta un tamaño. Se usa uno nominal: el promedio real de la categoría si hay 3 o más actividades terminadas, o 30 minutos si no. Ese tamaño **solo sirve para buscar**: la tarea se guarda sin duración.
- **Al completarla**, se pregunta de forma opcional cuánto tomó («No lo sé» es válido). Con esas respuestas la memoria aprende el promedio de la categoría.
- Una tarea sin duración no bloquea a otras actividades, porque no se sabe cuánto ocupa.

En los eventos sí hace falta saber a qué hora terminan.

La **energía** de la tarea es opcional. Si no se elige, se toma como media y no cambia el resultado.

### 3.3 Restricciones duras: qué horas existen

**Qué hace.** Construye la lista de huecos donde la actividad cabe de verdad. Parte de las horas en que la persona está despierta y resta todo lo que ya está ocupado.

| Se descuenta | Ejemplo para Laura |
| --- | --- |
| Horas de sueño | de 11:00 p. m. a 6:30 a. m. |
| Rutinas | almuerzo de 12:00 a 1:00 p. m. |
| Eventos y tareas con hora y duración | su clase de 2:00 a 4:00 p. m. |
| El pasado | si ya son las 10:00, nada antes |
| Lo posterior a la fecha límite | si es «antes del viernes», nada desde el viernes |

**Cambio de esta ronda: la disponibilidad sale del sueño y las rutinas.**

- **Antes**, la persona marcaba qué días y horas estaba disponible. Se quitó esa pregunta porque era una configuración larga y casi siempre repetía lo obvio: «estoy disponible cuando estoy despierta y no tengo otra cosa».
- **Ahora** las horas despierto son las disponibles. Para Laura: de 6:30 a. m. a 11:00 p. m., menos el almuerzo y sus compromisos.

**Agendar fuera de horario.** El algoritmo **nunca recomienda** un horario dentro del sueño o de una rutina. Pero la persona puede pedirlo a propósito, por ejemplo «llamar al aeropuerto a las 2 de la mañana».

- MoodyDo avisa: «Es tu horario de sueño».
- Si es una rutina, ofrece alternativas y, al final, «Agendar de todas formas».
- Si la persona lo confirma, se respeta y queda registrado.
- Si ocurre 3 o más veces en 30 días, el Perfil sugiere revisar el horario de sueño o la rutina. Si pasa tanto, quizá ese horario ya no es real.

### 3.4 Puntuación: cuál hueco es mejor

**Qué hace.** Cada hueco recibe una nota de 0 a 100. Primero se calculan los siete criterios por separado, cada uno de 0 a 100. Luego se combinan según su importancia relativa:

| Criterio | Importancia relativa | Qué mide |
| --- | ---: | --- |
| Prioridad | 22 % | Si la tarea es alta, media o baja. |
| Energía | 18 % | Si la energía proyectada a esa hora alcanza para lo que cuesta la tarea. |
| Urgencia | 18 % | Cuán cerca está la fecha límite (se mira una semana adelante). |
| Hora deseada | 14 % | Cuán cerca está de la hora que pidió. Si no pidió ninguna, lo importante y urgente tiende a ir antes. |
| Satisfacción | 10 % | Si la disfruta, le es neutral o le cuesta. |
| Preferencias | 10 % | Sus franjas productivas y el historial de cumplimiento en cada franja. |
| Equilibrio entre categorías | 8 % | Si esa categoría recibe menos o más tiempo del que la persona quiere darle. |

**Por qué esos pesos.**

- **Prioridad, energía y urgencia suman el 58 %.** Son las tres variables que el anteproyecto pone en el centro: importancia, estado de la persona y tiempo.
- **La hora deseada pesa bastante** porque cuando alguien pide «a las 9» lo normal es respetarlo.
- **El equilibrio entre categorías es el más liviano.** Es una aspiración, no una obligación, y nunca debe ganarle a un vencimiento.

**Ejemplo del equilibrio entre categorías.** Laura quiere dedicar el 40 % de su tiempo al estudio. En las últimas dos semanas solo le dedicó el 30 %. Ese criterio sube para las tareas de Estudio: le faltan 10 puntos, así que las favorece un poco. Si ya estuviera en 50 %, las frenaría un poco.

### 3.5 Asesor: qué se le muestra a la persona

**Qué hace.** Elige hasta **tres opciones** y explica cada una. La respuesta depende de la situación:

| Situación | Qué responde |
| --- | --- |
| Pidió una hora y está libre | Confirma, y añade avisos si los hay (día cargado, energía baja, poco margen antes de lo siguiente). |
| No pidió hora | Las tres mejores del puntaje. Si dio una fecha, las de ese día. |
| La hora pedida ya pasó | No se puede elegir y ofrece otras. |
| Choca con una actividad flexible | Ofrece mover la flexible (solo si tiene adónde ir), una hora cercana o la misma hora otro día. |
| Choca con una actividad fija | Lo explica y ofrece solo alternativas que sí caben. |
| Choca con una rutina | Alternativas y, al final, «Agendar de todas formas». |
| Cae en horas de sueño | Lo marca con un aviso. Solo se agenda si la persona lo confirma. |

**Qué revisa cuando se pide una hora:**

- si la actividad anterior terminará a tiempo y si hay margen antes de la siguiente;
- si el día ya está muy cargado (85 % o más de las horas despierto);
- la fecha límite;
- la energía proyectada para tareas exigentes;
- si otra tarea importante se quedaría sin espacio antes de su fecha;
- los patrones de la categoría, por ejemplo si se reprograma mucho.

**Regla de oro.** El asesor **nunca aplica nada**: la persona elige. Además, una actividad marcada como fija nunca se mueve sola.

**Cómo se conversa.** El panel de planificación funciona como una conversación corta:

1. La hoja «piensa» un momento.
2. Si la hora pedida está libre, dice «Está libre. ¿Lo confirmo?» y muestra la tarjeta tal como quedará guardada, con sus datos clave.
3. Si la persona pide «Cambiar hora», muestra hasta tres opciones como tarjetas. La de mayor puntaje va resaltada como «Recomendada», con su porqué.
4. «Prefiero otro día» abre un mes compacto. Allí se elige solo el día; ver 3.5.2.

#### 3.5.1 Las explicaciones: siempre con datos comprobables

Cada opción lleva una explicación hecha de **hechos**. Cada hecho sale de un dato concreto que la persona puede ir a comprobar en su calendario o su historial:

| Hecho | Ejemplo | De dónde sale |
| --- | --- | --- |
| Hora pedida | «Es la hora que me dijiste» | La hora escrita o elegida |
| Lo de antes | «Antes tienes “Parcial” (8:00–10:00), que es exigente» | La agenda de ese día, hasta 3 horas antes |
| Lo de después | «Después no tienes nada exigente cerca» | La agenda, hasta 3 horas después |
| Lo importante primero | «Va antes de “Informe”, que es exigente: así lo importante queda hecho primero» | La tarea es importante o se disfruta y lo que sigue es exigente |
| Energía | «Llegarías con cerca de 68 % de energía» | La misma estimación que usa el puntaje |
| Franja productiva | «Es una de tus franjas productivas (mañana, 8–12 h)» | El perfil |
| Historial por franja | «En esta franja solo completaste 1 de 5 tareas de Estudio» | La memoria de la categoría, con al menos 3 casos |
| Reprogramaciones | «Has reprogramado 4 de 9 tareas de Estudio» | La memoria de la categoría |
| Carga del día | «Ese día ya tienes 5 actividades (6 h)» | La agenda de ese día |
| Día siguiente | «Al día siguiente tienes 6 actividades: mejor adelantarlo» | La agenda del día siguiente |
| Fecha límite | «Vence el viernes: quedarían 2 días de margen» | El límite de la tarea |
| Equilibrio | «Estos días le has dado a Estudio menos tiempo del que quieres» | El criterio de equilibrio del puntaje |

- **El resumen** de cada opción toma los dos hechos más fuertes a favor. Por ejemplo: «Es tu franja productiva y el día siguiente ya está cargado».
- **Las demás opciones** dicen en qué se diferencian de la recomendada, en lugar de repetir lo mismo. Por ejemplo: «A favor: antes no tienes nada. En contra: ese día ya está cargado».
- **Comparar con la mejor:** si una opción tiene 10 puntos o más por debajo de la recomendada, el panel lo dice con datos antes de guardarla. Por ejemplo: «La mejor tiene 78 puntos y esta 52. Llegarías con poca energía (30 %)». Hay que confirmarlo con «Elegir de todas formas». La persona siempre puede elegirla; solo queda informada.
- **«Ver por qué»** despliega todos los hechos, el puntaje de cada criterio con su peso real y, cuando la razón es de orden (antes o después de algo, o adelantarse a un día cargado), una **línea del día animada** con las actividades reales.

#### 3.5.2 Elegir otro día en el calendario

Cuando la persona elige un día, MoodyDo:

1. busca en ese día y en los de al lado: el anterior si no ha pasado, y el siguiente;
2. ordena por puntaje y muestra hasta tres opciones, con al menos una del día elegido si cabe;
3. describe el día elegido con datos.

> «El miércoles 11 tienes 5 actividades: “Parcial”, “Turno”… Te recomiendo mejor el martes 10 a las 9:00.»

Si la persona insiste en su día, puede elegir la opción de ese día, con su aviso si es claramente peor.

#### 3.5.3 Quién eligió el horario

Cada actividad guarda si su horario lo **recomendó MoodyDo**, con la razón que se dio en ese momento, o si lo **eligió la persona**.

En el detalle de algo elegido a mano, si hoy el asesor ve un horario con al menos 10 puntos más, lo muestra: «Si yo lo hubiera elegido, te propondría…», con su porqué. No cambia nada; solo informa.

### 3.6 Memoria por categoría: lo que aprende

**Qué hace.** Cada vez que una actividad termina, guarda cifras de su categoría:

- cuánto se estimó y cuánto duró;
- si se cumplió, se movió o no se hizo;
- cómo quedó la energía;
- en qué franja ocurrió.

Guarda agregados, no las actividades. Por eso sobrevive a la limpieza de datos antiguos.

| Lo que aprende | Desde cuándo | Para qué |
| --- | --- | --- |
| Margen extra | 3 o más actividades terminadas | Si suele tardar más de lo que estima, busca huecos con un colchón (máximo 2 horas). |
| Duración sugerida | 3 o más actividades terminadas | Propone el promedio real cuando la duración no se sabe. |
| Patrón de reprogramación | 5 registros, con 40 % o más movidos | Avisa que esa categoría se mueve mucho y deja más holgura. |
| Cumplimiento por franja | Cada resultado | Alimenta el criterio de preferencias. |

**Ejemplo.** Laura estima 60 minutos para estudiar, pero en sus últimas cinco sesiones tardó 80, 90, 75, 85 y 90. MoodyDo aprende que suele faltarle tiempo:

- Para la próxima, busca huecos de unos 90 minutos.
- Sigue guardando la tarea con los 60 que ella eligió.
- Si nota el patrón, se lo dice en el Perfil.

Si una tarea se desmarca, lo que aportó a la memoria se resta. Así no quedan cifras falsas.

### 3.7 Energía

**Qué hace.** Estima la energía de la persona en cada momento del día, de 0 a 100 %. Es una ayuda para planificar, no una medición médica. Lo que la persona dice siempre manda.

**Punto de partida:**

- Si la persona dijo cómo se siente, ese valor.
- Si no, una referencia según las horas que pudo dormir.

**Durante el día:**

- Baja un poco con cada hora despierta.
- Cada tarea cuesta según su dificultad y su duración, y cuesta menos si se disfruta.
- Dentro de una franja productiva sube un poco.

**Cambios por lo que reporta la persona:**

| Lo que reporta | Cambio |
| --- | --- |
| «¿Cómo te sientes?»: genial / bien / normal / bajo / estresado / cansado | +10 / +5 / 0 / −5 / −5 / −10 |
| Tras una tarea: con energía / igual / cansado | +5 / 0 / −10 |
| Un descanso (siesta, pausa, dormir) | Sube según el tipo, y con el uso aprende cuánto recupera esa persona |

**Ejemplo.** A las 3:00 p. m. Laura tiene 32 % y le queda una tarea exigente.

- El Home muestra un aviso breve de energía baja, de unos 3 segundos, sin interrumpir.
- Si al terminar algo marca «cansado», MoodyDo ofrece descansar o pasar lo exigente a otro momento.
- Nada se mueve sin que ella lo acepte.

### 3.8 Actividades atrasadas

**Cambio de esta ronda.** Una actividad pasa a estar atrasada **desde el día siguiente** al que estaba programada.

- **Antes** había un «tiempo de espera» configurable (1 o 2 horas) y un «margen entre actividades». Se quitaron porque obligaban a configurar algo difícil de entender.
- **Ahora** la regla se explica en una frase: lo de hoy se puede completar hasta medianoche.

**Qué ocurre:**

- A las 9:00 del día siguiente llega una notificación con las pendientes. Se programa por adelantado, así que llega aunque la app esté cerrada.
- Al abrir una atrasada, MoodyDo pregunta «¿Llegaste a realizarla?»:

| Respuesta | Resultado |
| --- | --- |
| Sí, olvidé marcarla | Completada |
| No, quiero reagendarla | Se abre la planificación. **Nada cambia hasta elegir un horario nuevo**: entonces queda como no realizada y reagendada. Si se cierra sin elegir, vuelve la pregunta y la tarea queda igual |
| Ya no la necesito | Cancelada; no cuenta como incumplida |

**Reprogramar** es cambiarla antes de que se atrase. **Reagendar** es cambiarla después. Se cuentan por separado. La pantalla «Reprogramadas» muestra el horario original frente al nuevo.

### 3.9 Recomendaciones del Perfil

**Qué hace.** Compara lo que la persona declaró con lo que realmente hizo. Solo habla cuando hay datos suficientes y siempre muestra de dónde salen.

| Si observa | Recomienda |
| --- | --- |
| Una categoría recibe 10 puntos más o menos de lo deseado esta semana | «Esta semana dedicaste un 10 % más a estudio de lo previsto». |
| Una categoría ocupa el 60 % o más del tiempo | Revisar el equilibrio. |
| Termina sus actividades fuera de las franjas que declaró | Revisar sus franjas productivas. |
| Agenda 3 o más veces en sueño o en rutinas | Revisar el horario de sueño o la rutina. |
| Sus estimaciones fallan de forma constante | Ajustar la duración que suele poner. |

Describe sin juzgar ni afirmar causas, y **nunca cambia el perfil sola**.

### 3.10 Limpieza de datos antiguos (retención)

**Qué hace.** Una vez al día borra las actividades completadas o canceladas de más de 30 días, solo si ya quedaron en la memoria.

**Qué nunca borra:**

- lo pendiente;
- lo no realizado;
- el perfil;
- lo aprendido.

Los días activos se archivan para que la racha no se pierda.

### 3.11 Racha y logros

**Racha.** Un día cuenta si se completó al menos una actividad. La racha sigue viva si la última fue ayer. Mide constancia, no cantidad.

**Logros.** Son hitos sencillos:

| Logro | Cómo se consigue |
| --- | --- |
| Primer paso | Completar la primera actividad |
| Constancia | Tener una racha de 3 días |
| Semana completa | Tener una racha de 7 días |
| Buen plan | Cumplir 5 horarios recomendados sin moverlos |
| Buen ojo | Estimar bien la duración de 5 actividades |
| Sin vueltas | Completar 10 actividades en el horario elegido |
| Autoconocimiento | Contar cómo se sintió en 10 actividades |

Cada logro guarda **el día en que se desbloqueó**. Se celebra en el Home y queda en el historial de notificaciones.

---

## 4. Un caso completo: «Estudiar mañana a las 9»

Laura escribe la frase un domingo a las 8:00 p. m. Elige la categoría **Estudio**, prioridad **alta** y satisfacción **neutral**. No sabe cuánto le tomará.

**1. Interpretación.**

- Título: «Estudiar».
- Fecha: lunes.
- Hora: 9:00 a. m.

«mañana» y «a las 9» aparecen resaltados.

**2. Validación.**

- Ya tiene categoría, prioridad y satisfacción.
- No dio duración, y no se le inventa una. Para revisar que la hora tenga espacio se usa un tamaño nominal: Laura tiene 5 sesiones de estudio terminadas con un promedio real de 90 minutos, así que se miran **90 minutos**. La tarea se guardará sin duración.

**3. Espacios libres del lunes.**

- Despierta de 6:30 a. m. a 11:00 p. m.
- Menos el almuerzo (12:00 a 1:00 p. m.).
- Menos su clase (2:00 a 4:00 p. m.).
- Como su estudio suele alargarse, el algoritmo busca huecos con algo de margen.

Quedan estos huecos: 6:30 a 12:00, 1:00 a 2:00 y 4:00 a 11:00 p. m. El de 1:00 a 2:00 no alcanza para 90 minutos, así que se descarta.

**4. Puntuación de algunos inicios** (valores ilustrativos y redondeados):

| Inicio | Prioridad | Energía | Urgencia | Hora deseada | Satisfacción | Preferencias | Equilibrio | **Total** |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 9:00 a. m. | 100 | 85 | 40 | 100 | 50 | 90 | 70 | **≈ 78** |
| 10:00 a. m. | 100 | 80 | 40 | 80 | 50 | 90 | 70 | **≈ 74** |
| 4:00 p. m. | 100 | 55 | 40 | 10 | 50 | 40 | 70 | **≈ 55** |

Las 9:00 gana por cuatro razones:

- es la hora pedida;
- está dentro de su franja productiva;
- su energía de la mañana es alta;
- el estudio va algo atrasado frente a su 40 % deseado.

La prioridad y la urgencia valen lo mismo en las tres horas, así que no deciden entre ellas.

**5. Respuesta del asesor.**

- Las 9:00 está libre, así que la hoja dice «Está libre. ¿Lo confirmo?».
- Muestra la tarjeta tal como quedará y sus hechos clave: «Es la hora que me dijiste», «Es una de tus franjas productivas», «Llegarías con cerca de 70 % de energía».
- Si Laura toca «Cambiar hora», ve hasta tres tarjetas con la recomendada resaltada. Cada una dice en qué se diferencia.

**6. Laura acepta.**

- Se guarda.
- Se programa un aviso 10 minutos antes, a las 8:50, que llega aunque la app esté cerrada.
- Se abre el detalle de la actividad recién creada.

**7. Después.**

- El lunes Laura la completa. Indica que tardó 1 hora 45 minutos y que se siente «con energía».
- La memoria de Estudio suma una muestra más: el promedio sube un poco y el margen se ajusta.
- Su energía sube 5 puntos.
- El día cuenta para la racha.
- Si era su primera actividad, se desbloquea «Primer paso» con la fecha del lunes.

---

## 5. Qué es del algoritmo y qué es complemento

En la app, lo propio del algoritmo lleva la insignia **«Moody»** (una hojita). Al tocarla, explica qué hace esa parte, su regla con los números reales y cómo comprobarlo. El Perfil incluye además «¿Cómo funcionas?», una presentación animada del algoritmo.

| Fundamental (algoritmo) | Complemento |
| --- | --- |
| Restricciones duras: sueño, rutinas, agenda, límite | Intérprete de texto: ayuda a escribir, pero se puede ajustar o reemplazar |
| Puntuación ponderada (siete criterios) | Notificaciones |
| Asesor y explicaciones con datos | Racha y logros |
| Memoria por categoría | Diseño, animaciones y sonidos |
| Energía estimada | Sincronización |
| Atrasadas y reagendar | |
| Calidad de planificación y recomendaciones | |

La **calidad de planificación** se dice en palabras: muy bien desde 85 %, bien desde 70 %, mejorable desde 55 %, regular desde 40 % y no muy bien por debajo. Al abrirla, primero aparece un resumen de por qué, con las cifras, y debajo las listas plegadas.

## 6. Qué decide siempre la persona

- **Qué hacer** y su categoría, prioridad y satisfacción.
- **Cuándo hacerlo.** El algoritmo propone y la persona elige. Puede agendar incluso en horas de sueño o en una rutina, con aviso.
- **Si algo se mueve.** Ninguna actividad cambia de horario sin su confirmación, y las fijas nunca se mueven.
- **Su perfil.** Las recomendaciones sugieren, pero no cambian nada solas.
- **Su energía.** Lo que dice siempre reemplaza la estimación.

## 7. Límites conocidos

- **Es heurístico.** Da buenas soluciones, no garantiza la óptima.
- **Depende de lo que la persona registra.** Si no marca lo que hace, aprende menos.
- **La energía es una estimación.** No mide el cansancio real; se apoya en lo que la persona cuenta.
- **Las duraciones estimadas** son una referencia hasta que hay al menos tres actividades terminadas por categoría.
- **No conoce compromisos externos** que no se hayan escrito en la aplicación. El anteproyecto excluye la integración con otros calendarios.
- **El intérprete de texto** entiende las formas más comunes del español para fechas, horas y duraciones, no todas.

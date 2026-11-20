# El algoritmo de MoodyDo

Este documento explica cómo decide MoodyDo dónde ubicar una actividad. Cubre:

- qué tipo de algoritmo es;
- por qué se eligió ese diseño, a partir del anteproyecto;
- cómo funciona cada parte del flujo, con ejemplos.
- **árboles de flujo** para crear, completar, reprogramar y resolver atrasadas, con casos para probarlos en la app (sección 8).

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
5. **Conversar:** revisar la agenda, preguntar solo lo necesario y recomendar **dónde** ubicarla (día, jornada y antes o después de qué).
6. **La persona elige la hora** y se guarda.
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

Mientras escribe, «mañana», «a las 9» y «durante 2 horas» se resaltan en el texto. La fecha y la hora se ven en su círculo con el rango completo («Mañana 09:00–11:00»); la X de ese círculo borra a la vez el valor y lo escrito.

**Horas sin mañana ni tarde.** Si escribe «hoy a las 9» a las 2:00 p. m., ya pasaron las 9 de la mañana pero no las 9 de la noche, así que se entiende **9:00 p. m.** Si lo escribe a las 7:00 a. m., se entiende 9:00 a. m. Cuando la persona dice «de la mañana» o «a. m.», se respeta siempre.

Lo mismo vale para los rangos: «trabajar de 6 a 11» escrito a las 3:00 p. m. se entiende **de 6:00 a 11:00 p. m.**, porque las 6 de la mañana ya pasaron.

**Qué ya no hace.** Antes adivinaba la categoría por las palabras. Se quitó porque se equivocaba con frecuencia («estudiar para la reunión» no es Estudio) y la persona tenía que corregirla. Ahora la categoría siempre la elige la persona, de una fila con colores e iconos.

### 3.2 Validación

**Qué hace.** Antes de planificar comprueba lo mínimo. Lo obligatorio depende de qué tan importante es la actividad, para que una tarea rápida («comprar comida para el perro») se guarde en dos toques:

| | Tarea | Evento |
| --- | --- | --- |
| Título | Sí | Sí |
| Importancia | Sí (empieza en media; un toque la cambia) | Sí |
| Día | Lo pregunta la conversación (puede quedar sin fecha) | Sí |
| Inicio y fin | No | Sí |
| Categoría | Si la importancia es alta o media | Sí |
| Satisfacción | Si la importancia es alta o media, salvo en «Deberes personales» | Sí |
| Energía | **No se pregunta** | **No se pregunta** |

**Por qué esta regla.** Lo de importancia baja es justo la tarea rápida. Lo alto o medio es lo que conviene ubicar bien, y ahí la categoría y la satisfacción sí cambian la recomendación (historial por categoría, equilibrio, lo disfrutable antes de lo pesado). En «Deberes personales» la satisfacción aporta poco.

**La energía de la actividad ya no se pregunta.** Lo que una actividad gasta solo se sabe al terminarla (ver 3.7).

La **duración de una tarea es opcional y no se inventa**. Muchas veces no se sabe cuánto tomará algo, y poner 60 minutos por defecto daba bloques falsos en el calendario.

- **Si la persona pidió una hora** («a las 9»), la tarea se guarda a esa hora y sin duración. En el día aparece como un recuadro en ese momento.
- **Si no pidió hora**, para buscar un hueco hace falta un tamaño. Se usa uno nominal: el promedio real de la categoría si hay 3 o más actividades terminadas, o 30 minutos si no. Ese tamaño **solo sirve para buscar**: la tarea se guarda sin duración.
- **Al completarla**, se pregunta de forma opcional cuánto tomó; la rueda empieza en «No sé», y con «No sé» el dato no se registra. Si la tarea tenía una duración estimada, el tiempo real se compara con ella y la memoria aprende el promedio de la categoría. Si se creó sin duración, el tiempo real se guarda en la tarea, pero no entra en ese promedio.
- Una tarea sin duración no bloquea a otras actividades, porque no se sabe cuánto ocupa.

En los eventos sí hace falta saber a qué hora terminan.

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

**Por qué los puntajes se parecían.** Antes se puntuaban inicios de 15 en 15 minutos, y dos horarios cercanos salían casi iguales (uno o dos puntos de diferencia). No era un error de cálculo, sino del diseño:

- **Prioridad, satisfacción y urgencia** son de la tarea, no del horario. La urgencia se mide desde *ahora*. Valen lo mismo en todos los horarios y suman la mitad del peso.
- **La energía** quedaba neutra si no se había elegido la de la tarea.
- **Lo único que cambiaba** entre las 9:00 y las 9:15 era la hora deseada, las preferencias y, poco, el equilibrio.

**Cómo se resolvió.**

- Ahora se comparan **ventanas**: un hueco libre de una jornada (por ejemplo, «el martes en la tarde, de 3:00 a 5:30»), puntuado en su punto medio y con lo que hay alrededor. Dos ventanas sí se diferencian.
- La energía compara la energía que habrá en esa ventana con lo que suele gastar esa categoría (ver 3.7), así que nunca queda neutra.
- Al explicar, los criterios que valen igual en todas las opciones se agrupan en una línea («Prioridad, satisfacción y urgencia: iguales en todas las opciones»). Solo se detallan los que sí distinguen.

### 3.5 La conversación: recomendar dónde, no una hora exacta

**Qué cambió y por qué.** Antes el asesor proponía horas exactas (9:15, 10:00…) que casi nunca coincidían con lo que la persona quería, y mostraba tres opciones de golpe con mucho texto. Ahora funciona como una secretaria: revisa la agenda, pregunta solo lo necesario y **recomienda dónde** ubicar la actividad (el día, la jornada y antes o después de qué). **La hora la elige la persona** con una rueda.

**Las jornadas** se ajustan a las horas despierta de cada persona: la mañana va desde que se levanta hasta las 12:00, la tarde de 12:00 a 6:00 p. m. y la noche desde las 6:00 p. m. hasta la hora de dormir.

#### El orden de los pilares (y por qué)

| # | Pilar | Por qué va en ese lugar |
| --- | --- | --- |
| 1 | **Disponibilidad** (sueño, rutinas, agenda, lo que ya pasó) | Lo imposible se descarta antes de opinar. Es lo primero que hace una secretaria: mirar la agenda. |
| 2 | **Importancia** | Decide qué tan pronto conviene hacerla y si puede adelantarse a otras. |
| 3 | **Fecha y si se puede mover** (antes o después del día pedido) | Define en qué días buscar. |
| 4 | **Jornada que pide la persona** | Es su intención: se respeta primero y solo se sugiere otra con una razón clara. |
| 5 | **Franjas productivas y energía** | Ajusta la jornada pedida con lo que la persona declaró y con su energía. |
| 6 | **Lo que hay antes y después** | Decide la posición: «antes del Gimnasio», «después de la Clase». Lo importante o disfrutable va antes de lo pesado. |
| 7 | **Carga del día y del siguiente, fecha límite** | Desempata entre días: mejor un día liviano, o adelantarse si mañana está lleno. |
| 8 | **Historial** (cumplimiento por franja, reprogramaciones) | Afina con lo que de verdad pasó. Va al final porque necesita datos acumulados. |

La satisfacción y el equilibrio entre categorías siguen en el puntaje con poco peso: desempatan.

#### Los eventos (tienen inicio y fin)

Al crear un evento, la barra ya exige el día, el inicio y el fin (o «todo el día»), así que los pasos 1 y 2 solo aparecen al reprogramarlo o al buscarle «otro momento».

1. **¿Tiene día?** Si no, pregunta «¿Qué día es?».
2. **¿Tiene inicio y fin?** Si no, los pide con dos ruedas.
3. **Revisa ese rango en la agenda.**
   - **Libre:** «Está libre», con una línea de contexto («Antes tienes Clase a las 8; después estás libre») y el día en un mini calendario.
   - **Se cruza con algo:** «A esa hora ya tienes: Reunión (2:00–4:00)». Ofrece tres caminos:
     - **Guardar de todas formas:** conviven.
     - **Mover una de ellas:** pregunta cuál y a qué día, y MoodyDo evalúa ese día para la actividad movida.
     - **Este evento en otro momento:** pregunta el día y la jornada, y muestra dónde cabe.
   - **Cae en una rutina o en horas de sueño:** lo dice; nunca lo recomienda, pero la persona puede guardarlo igual.

#### Las tareas (como una lista de compras)

1. **¿Tiene día?** Si no: «¿Para cuándo?» con Hoy, Mañana, Esta semana, Elegir día o **Sin fecha**. Sin fecha queda en la lista «Sin fecha» del inicio.
2. **¿Tiene hora?**
   - Sí: revisa esa hora (paso 5).
   - No, y es hoy o mañana: pregunta la jornada (paso 3).
   - No, y es un día más lejano: pregunta si se puede mover (paso 4).
3. **«¿En qué jornada?»** Solo ofrece las que quedan: a las 3:00 p. m., «ahora–6:00 p. m. (tarde)» y «noche». Luego dice qué huecos hay («En la tarde tienes libre de 3:00 a 5:30, antes del Gimnasio») y, si otra jornada es claramente mejor (10 puntos o más), lo dice con su porqué. La persona marca la hora con la rueda o elige «Sin hora».
4. **Día lejano:** «¿Se puede hacer antes del martes?» con tres respuestas: **solo ese día**, **antes o ese día**, **ese día o después**. Con margen, busca en esos días y muestra hasta tres ubicaciones en un mini calendario de la semana; la recomendada brilla.
5. **Con día y hora:** si está libre, lo dice con sus vecinos. Si es importante y la hora es mala (poca energía, después de algo exigente, fuera de sus franjas), recomienda otra jornada; la persona decide.

#### Cuántas opciones

- **Día fijo:** todas las opciones son de ese día (huecos distintos de una o varias jornadas).
- **Con margen de días:** se reparten entre días o jornadas para que no sean casi iguales.
- **Un solo hueco posible:** se muestra solo ese, sin rellenar.

#### Cómo se ve

- Una pregunta a la vez, con la hoja y su gesto. Cada paso tiene **Atrás**, y la X vuelve a la barra con lo escrito intacto. Nada se guarda hasta el final.
- Las opciones aparecen como bloques en un **mini calendario** con las actividades reales. Al tocar una, primero se ve su porqué y luego «Elegir».
- **Reprogramar** es la misma conversación, y nunca vuelve a proponer el lugar donde ya estaba.

**Regla de oro.** El algoritmo **nunca aplica nada solo**: la persona elige. Una actividad fija nunca se mueve sin su confirmación.

#### 3.5.1 Las explicaciones: siempre con datos comprobables

Cada opción lleva una explicación hecha de **hechos**. Cada hecho sale de un dato concreto que la persona puede ir a comprobar en su calendario o su historial:

| Hecho | Ejemplo | De dónde sale |
| --- | --- | --- |
| Hora pedida | «Es la hora que me dijiste» | La hora escrita o elegida |
| Lo de antes | «Antes tienes “Parcial” (8:00–10:00), que es exigente» | La agenda de ese día, hasta 3 horas antes |
| Lo de después | «Después no tienes nada exigente cerca» | La agenda, hasta 3 horas después |
| Lo importante primero | «Va antes de “Informe”, que es exigente: así lo importante queda hecho primero» | La tarea es importante o se disfruta y lo que sigue es exigente |
| Energía | «A esa hora tendrás energía alta (70 %); tus tareas de Estudio suelen tener un gasto moderado (6 %)» | La curva del día y el historial de la categoría |
| Franja productiva | «Es una de tus franjas productivas (mañana, 8–12 h)» | El perfil |
| Historial por franja | «En esta franja solo completaste 1 de 5 tareas de Estudio» | La memoria de la categoría, con al menos 3 casos |
| Reprogramaciones | «Has reprogramado 4 de 9 tareas de Estudio» | La memoria de la categoría |
| Carga del día | «Ese día ya tienes 5 actividades (6 h)» | La agenda de ese día |
| Día siguiente | «Al día siguiente tienes 6 actividades: mejor adelantarlo» | La agenda del día siguiente |
| Fecha límite | «Vence el viernes: quedarían 2 días de margen» | El límite de la tarea |
| Equilibrio | «Estos días le has dado a Estudio menos tiempo del que quieres» | El criterio de equilibrio del puntaje |

- **El resumen** de cada opción toma los dos hechos más fuertes a favor. Por ejemplo: «Es tu franja productiva y el día siguiente ya está cargado».
- **Las demás opciones** dicen en qué se diferencian de la recomendada, en lugar de repetir lo mismo. Por ejemplo: «A favor: antes no tienes nada. En contra: ese día ya está cargado».
- **Comparar con la mejor:** si otra jornada tiene 10 puntos o más que la elegida, se dice con datos. La persona siempre puede quedarse con la suya; solo queda informada.
- **El porqué** de cada ubicación muestra sus hechos y solo los criterios que la distinguen; los que valen igual en todas se agrupan en una línea.

#### 3.5.2 Elegir otro día en el calendario

Cuando la persona elige un día, MoodyDo:

1. describe el día elegido con datos;
2. muestra hasta tres ubicaciones en ese día (jornada y posición), en el mini calendario;
3. la persona toca una, lee su porqué y marca la hora.

> «El miércoles 11 tienes 5 actividades: “Parcial”, “Turno”… En la tarde te queda libre de 4:00 a 6:00, después del Turno.»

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

**Qué cambió y por qué.** Antes la energía se estimaba con varias reglas y se preguntaba durante el día («¿Cómo te sientes?»). Era difícil de entender y de comprobar. Ahora sigue **reglas fijas, como en un juego**, que la persona puede ver en el panel de energía y comprobar con la calculadora. Durante el día **no se pregunta**.

**Datos de partida.** En la configuración se piden márgenes de sueño: «me acuesto entre 10:30 y 11:30 p. m.» y «me levanto entre 6:00 y 7:00 a. m.». Se usa la mitad de cada margen.

| Regla | Valor |
| --- | --- |
| Al despertar | Lo que responda en «¿Cómo amaneciste?» (una vez al día, opcional): superbién 100 %, normal 85 %, cansado 70 %. Sin respuesta, 100 % |
| Durante el día | Baja en línea recta hasta **5 %** a la hora de dormir |
| **Modo Focus** (sus franjas productivas) | Baja a la **mitad** de velocidad |
| Completar una tarea | **−3 %** |
| Asistir a un evento | **−6 %** más **−2 % por hora** (máximo −16 %) |
| Cómo terminó | Superfeliz ×1; normal ×1,25; aburrida ×1,5 sobre el gasto |
| Descansar | **+8 %** cada 30 minutos, hasta +16 % al día |

La pendiente se calcula para que, con el modo Focus incluido, llegue justo a 5 % a la hora de dormir.

**Ejemplo.** Laura despierta a las 6:30 a. m. y se acuesta a las 11:00 p. m. (16,5 horas), con 4 horas de Focus en la mañana. Si amaneció «superbién»:

- fuera de Focus baja unos **6,6 % por hora**; en Focus, unos **3,3 %**;
- a las 3:00 p. m. completó una tarea de Estudio y terminó «normal»: gasta 3 × 1,25 ≈ **4 %** (gasto **moderado**);
- el panel de energía muestra la curva del día, cuánto baja por hora ahora, lo que gastó hoy y estas reglas.

**Palabras primero, porcentaje entre paréntesis.**

| Energía que queda | Palabra |
| --- | --- |
| 70 % o más | alta |
| 50–69 % | buena |
| 35–49 % | media |
| 15–34 % | baja |
| menos de 15 % | muy baja |

| Gasto | Palabra |
| --- | --- |
| 3 % o menos | leve |
| 4–7 % | moderado |
| 8–11 % | alto |
| 12 % o más | muy alto |

**Cómo la usa el algoritmo.** El criterio de energía compara la energía que habrá en cada ventana con el **gasto esperado** de la actividad. El gasto esperado no se pregunta: es el promedio de lo que gastaron, al completarse, las actividades de esa categoría (con 3 o más), o el gasto base del tipo si aún no hay historial. Una ventana donde quede energía de sobra puntúa mejor, y lo importante pide más margen.

**Cerca de la hora de dormir.** Si quedan 3 horas o menos para dormir, la energía es baja y aún hay cosas pendientes hoy, MoodyDo lo dice una vez: «Te queda poca energía. ¿Movemos algo para mañana y descansas?». Nada se mueve sin que la persona lo acepte.

**Colores sin alarmas.** Azul con la energía llena, verde hacia el 65 %, café anaranjado hacia el 35 % y rojo solo cerca del 15 %.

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

Laura escribe la frase un domingo a las 8:00 p. m. Elige la categoría **Estudio**, prioridad **alta** y satisfacción **neutral** (con importancia alta, ambas son obligatorias). No sabe cuánto le tomará.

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

**4. Puntuación** (valores ilustrativos y redondeados). Como pidió una hora, se revisa esa hora; si no la hubiera pedido, se compararían ventanas (la mañana, la tarde…), no inicios sueltos. Para ver por qué gana la mañana:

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

**5. La conversación.**

- Pidió día y hora, así que MoodyDo revisa esa hora: las 9:00 está libre.
- Dice «Está libre» con sus vecinos («Antes no tienes nada; después, el almuerzo a las 12:00») y los hechos clave: es la hora que pidió, es su franja productiva y a esa hora tendrá energía alta.
- Si la hora fuera mala para algo importante, le recomendaría otra jornada; Laura decide.

**6. Laura acepta.**

- Se guarda.
- Se programa un aviso 10 minutos antes, a las 8:50, que llega aunque la app esté cerrada.
- Se abre el detalle de la actividad recién creada.

**7. Después.**

- El lunes Laura la completa. En la ventana elige la carita «superfeliz» y en la rueda 1 h 45 min.
- El botón «Terminada» dice «⚡ Gasto leve»: 3 % por ser tarea, ×1 por terminar superfeliz.
- La memoria de Estudio suma una muestra más: el promedio de duración sube un poco y también se guarda lo que gastó.
- El día cuenta para la racha.
- Si era su primera actividad, se desbloquea «Primer paso» con la fecha del lunes.

---

## 5. Qué es del algoritmo y qué es complemento

En la app, lo propio del algoritmo lleva la insignia **«Moody»** (una hojita). Al tocarla, explica qué hace esa parte, su regla con los números reales y cómo comprobarlo. El Perfil incluye además «¿Cómo funcionas?», una presentación animada del algoritmo.

| Fundamental (algoritmo) | Complemento |
| --- | --- |
| Restricciones duras: sueño, rutinas, agenda, límite | Intérprete de texto: ayuda a escribir, pero se puede ajustar o reemplazar |
| Puntuación ponderada (siete criterios) | Notificaciones |
| Conversación que recomienda dónde, y explicaciones con datos | Racha y logros |
| Memoria por categoría | Diseño, animaciones y sonidos |
| Energía con reglas fijas y gasto por categoría | Sincronización |
| Atrasadas y reagendar | |
| Calidad de planificación y recomendaciones | |

La **calidad de planificación** se dice en palabras: muy bien desde 85 %, bien desde 70 %, mejorable desde 55 %, regular desde 40 % y no muy bien por debajo. Al abrirla, primero aparece un resumen de por qué, con las cifras, y debajo las listas plegadas.

## 6. Qué decide siempre la persona

- **Qué hacer** y su categoría, prioridad y satisfacción.
- **Cuándo hacerlo.** El algoritmo recomienda dónde (día, jornada, posición) y la persona elige la hora. Puede agendar incluso en horas de sueño o en una rutina, con aviso.
- **Si algo se mueve.** Ninguna actividad cambia de horario sin su confirmación, y las fijas nunca se mueven.
- **Su perfil.** Las recomendaciones sugieren, pero no cambian nada solas.
- **Cómo empieza su día.** «¿Cómo amaneciste?» fija la energía de partida; es opcional.

## 7. Límites conocidos

- **Es heurístico.** Da buenas soluciones, no garantiza la óptima.
- **Depende de lo que la persona registra.** Si no marca lo que hace, aprende menos.
- **La energía sigue reglas fijas.** No mide el cansancio real; es una referencia sencilla y comprobable para planificar.
- **Las duraciones estimadas** son una referencia hasta que hay al menos tres actividades terminadas por categoría.
- **No conoce compromisos externos** que no se hayan escrito en la aplicación. El anteproyecto excluye la integración con otros calendarios.
- **El intérprete de texto** entiende las formas más comunes del español para fechas, horas y duraciones, no todas.

---

## 8. Árboles de flujo para probar en la app

Esta sección sirve para **validar a mano** que la app hace lo que el algoritmo promete. Cada árbol parte de una acción de la persona y recorre todas las ramas posibles, con:

- **los datos que se tienen** al llegar a cada paso;
- **lo que se pregunta** y las respuestas posibles;
- **lo que se guarda** al final, y lo que aprende la memoria.

Al final de cada árbol hay una tabla de **casos de prueba**: qué preparar, qué hacer y qué debe pasar. Los árboles describen el comportamiento real de esta versión, no el ideal; donde algo es una limitación conocida, se dice.

### 8.0 Cómo leer los árboles

| Signo | Significado |
| --- | --- |
| `◆` | MoodyDo pregunta o revisa algo |
| `[Botón]` | Lo que la persona toca |
| `→` | A dónde lleva |
| `■` | Final: se guarda o se cierra |
| `(datos: …)` | Lo que ya se sabe en ese punto |

**Reglas que valen en todos los árboles:**

- **Nada se guarda** hasta el último paso. La **X** de la conversación la cierra y la barra conserva el texto y los círculos tal como estaban.
- **Atrás** vuelve a la pregunta anterior, con la respuesta que se había dado.
- **Las jornadas** dependen del sueño de la persona: mañana desde que se levanta hasta las 12:00, tarde de 12:00 a 6:00 p. m., noche de 6:00 p. m. hasta que se acuesta. Solo se ofrecen las que **aún no han pasado** y en las que quedan al menos 15 minutos.
- **Un hueco** sirve si cabe la actividad: con su duración, o con un tamaño nominal si no la tiene (el promedio real de la categoría con 3 o más muestras, o 30 minutos). El tamaño nominal solo sirve para buscar; la tarea se guarda sin duración.
- **Se busca como máximo 14 días** hacia adelante.

**Perfil sugerido para probar.** Así los resultados se pueden predecir:

- Sueño: se acuesta entre 10:30 y 11:30 p. m. y se levanta entre 6:00 y 7:00 a. m. (mitades: 11:00 p. m. y 6:30 a. m.).
- Franja productiva: la mañana.
- Una rutina: almuerzo de lunes a viernes, 12:00 a 1:00 p. m.
- En la agenda de mañana: un evento fijo «Clase» de 2:00 a 4:00 p. m.

---

### 8.1 Crear una actividad

#### Paso 1: la barra (antes de hablar con el algoritmo)

```text
Escribe en la barra
│
◆ ¿Qué tipo? (botón de la izquierda)
├── Nota ─────────► ver 8.1.1
├── Tarea ────────► ver 8.1.2
└── Evento ───────► ver 8.1.3
```

Mientras escribe, la barra entiende el texto (ver 3.1):

| Escribe | Queda | Observación |
| --- | --- | --- |
| «mañana», «el viernes», «el 20» | Día | Se ve en el círculo de fecha |
| «a las 9» | Hora | Sin día escrito, la hora queda **sin día**: la conversación preguntará el día |
| «a las 9» escrito después de las 9 a. m. de hoy | 9:00 **p. m.** | Solo si es hoy y la de la noche aún no pasó |
| «de 6 a 11» escrito a las 3 p. m. | 6:00 a 11:00 **p. m.** | Lo mismo para los rangos |
| «durante 2 horas» | Duración | |
| «antes del viernes» | Fecha límite (solo tareas) | Se ve como etiqueta, porque no tiene círculo |

**Requisitos al tocar Guardar.** Si falta algo, la barra no abre la conversación: dice «Todavía necesitas indicar …» y resalta en ámbar el círculo que falta.

| Dato | Nota | Tarea de importancia **baja** | Tarea **media o alta** | Evento |
| --- | --- | --- | --- | --- |
| Título | Sí | Sí | Sí | Sí |
| Importancia | — | Sí (empieza en media) | Sí | Sí |
| Categoría | — | No | **Sí** | Sí |
| Satisfacción | — | No | **Sí**, salvo «Deberes personales» | Sí |
| Día | — | No (se pregunta) | No (se pregunta) | **Sí**, en la barra |
| Inicio y fin | — | No | No | **Sí**, en la barra (o «todo el día») |
| Duración | — | Opcional | Opcional | Sale de inicio y fin |
| Energía | No se pide | No se pide | No se pide | No se pide |

#### 8.1.1 Nota

```text
Nota (datos: título)
│
◆ ¿Tiene título?
├── No → «Cuéntame qué quieres hacer.»
└── Sí → ■ Se guarda como nota. No pasa por el algoritmo.
          Se ve en el acceso «Notas» del inicio.
```

Una nota **no se completa ni se reprograma**: solo se puede convertir en tarea (ver 8.6).

#### 8.1.2 Tarea

```text
Tarea (datos: título, importancia; categoría y satisfacción si es media o alta;
       quizá día, hora, duración o fecha límite)
│
◆ T0 ¿Tiene día?
├── No, pero tiene fecha límite («antes del viernes»)
│     → busca ubicaciones de hoy hasta el límite ─────────────► U (varios días)
├── No (con o sin hora)
│     ◆ «¿Para cuándo?»
│     ├── [Hoy] ──────────► T1 con hoy
│     ├── [Mañana] ───────► T1 con mañana
│     ├── [Esta semana] ──► U (de hoy al domingo)
│     ├── [Elegir día] ───► calendario → T1 con ese día
│     └── [Sin fecha] ────► ■ se guarda sin día; queda en «Sin fecha» del inicio
└── Sí ───────────────────► T1
│
◆ T1 ¿Tiene hora?
├── Sí ─────────────────────────────────────────────────────► R (revisar esa hora)
├── No, y el día es hoy o mañana ──────────────────────────► T2
└── No, y el día es más lejano ────────────────────────────► T3
│
◆ T2 «¿En qué jornada de hoy/de mañana?»
│   (solo las jornadas que quedan; si no queda ninguna:
│    «Hoy ya no te quedan horas despierto. ¿Otro día?» → T0)
├── [Mañana · 6:30–12:00] ─┐
├── [Tarde · 12:00–18:00] ─┼─► U (ese día, esa jornada)
├── [Noche · 18:00–23:00] ─┘
└── [Que Moody elija] ──────► U (ese día, todas las jornadas)
│
◆ T3 «¿Se puede hacer antes o después del martes?»
├── [Solo ese día] ─────► queda **fija** en ese día → T2 con ese día
├── [Antes o ese día] ──► U (de hoy al martes)
└── [Ese día o después] ► U (del martes al jueves: ese día y dos más)
```

```text
U  Ubicaciones (datos: tarea, días posibles, quizá una jornada)
│
◆ ¿Hay huecos donde quepa?
├── No, y había una jornada pedida:
│     ◆ ¿Cabe en otra jornada de ese día?
│     ├── Sí → «En la tarde no te queda espacio; en la noche sí (7:00–9:00).»
│     │        y muestra esa
│     └── No → «…no te queda espacio, ni en otra jornada de ese día.» → [Otro día] → T0
├── No, sin jornada pedida → «No encuentro espacio en esos días.» → [Otro día] → T0
└── Sí → hasta 3 ubicaciones en el mini calendario; la mejor brilla
      │   · un solo día: todas de ese día
      │   · varios días: nunca dos de la misma jornada del mismo día
      │   · si la jornada pedida tiene hueco pero otra es 10 puntos o más mejor:
      │     «…Aunque te recomendaría la noche: …» y la muestra también
      │
      ◆ Toca una → ve su porqué (hechos y criterios que distinguen;
      │            los iguales se agrupan en una línea)
      ├── [Prefiero otro día] → T0
      └── [Elegir este lugar]
            ◆ «¿A qué hora? Tienes libre de 3:00 a 5:30.» (rueda)
            ├── [Sin hora] → ■ se guarda ese día, sin hora
            └── [Una hora] → R, viniendo de una ubicación
```

```text
R  Revisar una hora (datos: día, hora; duración o tamaño nominal)
│
◆ ¿Qué hay a esa hora?
├── Libre
│   ├── Venía de una ubicación propuesta → ■ se guarda sin volver a preguntar
│   │                                       (origen: «Lo recomendó MoodyDo»)
│   └── La hora la dio la persona:
│         «Está libre. Antes tienes «X» a las 8:00 y después «Y» a las 2:00.»
│         ◆ ¿Es de importancia alta y ese día hay una jornada 10 puntos o más mejor?
│         ├── No  → [Guardar] → ■ (origen: «Lo elegiste tú»)
│         └── Sí  → «Es importante: te recomendaría la mañana, antes de «Clase».»
│                   ├── [Así está bien] → ■
│                   └── [Ver otra jornada] → T2 con ese día
├── Se cruza con actividades → «A esa hora ya tienes: «Clase» (2:00), …»
│     ├── [Guardar de todas formas] → ■ conviven
│     ├── [Mover una de ellas] → ver «Mover otra actividad» en 8.1.3
│     │     (solo si alguna de ellas no es un evento fijo)
│     └── [Otro momento] → T0 (conserva la duración)
├── Cae en una rutina → «A esa hora tienes tu rutina «Almuerzo».»
│     ├── [Guardar de todas formas] → ■ queda en el registro de fuera de horario
│     └── [Otro momento] → T0
└── Cae en horas de sueño → «Es tu horario de sueño.»
      ├── [Guardar de todas formas] → ■ queda en el registro de fuera de horario
      └── [Otro momento] → T0
```

**Qué se guarda al final de una tarea:**

- el día, y la hora si se eligió (una tarea **sin duración no bloquea** a las demás);
- **fija** si respondió «Solo ese día»; si no, flexible;
- el **origen**: «Lo recomendó MoodyDo» con su razón, o «Lo elegiste tú»;
- en la memoria de la categoría: una **aceptación** si eligió un lugar propuesto. Si vio lugares propuestos y cerró sin elegir, un **rechazo**.

Después de guardar, se abre el detalle de la actividad recién creada y la hoja dice «Listo: hoy a las 4:00».

**Casos de prueba de tareas** (con el perfil sugerido; «ahora» es un lunes a las 3:00 p. m.):

| # | Escribe | Qué hacer | Qué debe pasar |
| --- | --- | --- | --- |
| T-1 | «Comprar comida perro», importancia baja | Guardar | Pregunta «¿Para cuándo?» sin pedir categoría ni satisfacción |
| T-2 | Lo mismo, importancia media | Guardar | «Todavía necesitas indicar la categoría y cómo te sientes con ella» |
| T-3 | Tarea media de «Deberes personales» sin satisfacción | Guardar | No pide la satisfacción |
| T-4 | «Estudiar» | [Sin fecha] | Se guarda y aparece en «Sin fecha» del inicio |
| T-5 | «Estudiar hoy» | — | Pregunta la jornada y **no ofrece la mañana** (ya pasó) |
| T-6 | «Estudiar hoy», a las 11:30 p. m. | — | «Hoy ya no te quedan horas despierto. ¿Otro día?» |
| T-7 | «Estudiar mañana» | [Tarde] | Ubicaciones solo de la tarde de mañana, después de «Clase» o antes de ella |
| T-8 | «Estudiar mañana» | [Que Moody elija] | Hasta 3 ubicaciones de mañana, en distintas jornadas o huecos |
| T-9 | «Estudiar el viernes» | [Solo ese día] → jornada → hora | Se guarda fija el viernes |
| T-10 | «Estudiar el viernes» | [Antes o ese día] | Ubicaciones de hoy al viernes, nunca dos en la misma jornada del mismo día |
| T-11 | «Informe antes del jueves» | — | Sin preguntar el día, propone lugares de hoy al jueves |
| T-12 | «Estudiar a las 9» | — | Pregunta el día primero; luego revisa las 9:00 |
| T-13 | «Estudiar mañana a las 3», importancia media | — | «A esa hora ya tienes: «Clase» (2:00)» con las tres opciones |
| T-14 | «Estudiar mañana a las 12:30» | — | «A esa hora tienes tu rutina «Almuerzo»» |
| T-15 | «Estudiar mañana a las 5 a. m.» | — | «Es tu horario de sueño.» |
| T-16 | Tarea de importancia **alta** «mañana a las 10 p. m.» | — | «Está libre» y, si la mañana es mucho mejor, «Es importante: te recomendaría…» |
| T-17 | Cualquier tarea con lugares propuestos | Tocar una ubicación | Primero su porqué; los criterios iguales salen en una sola línea |
| T-18 | Cualquiera | Avanzar dos pasos, [Atrás] y luego la X | Atrás vuelve a la pregunta anterior; la X deja la barra como estaba y no guarda nada |

#### 8.1.3 Evento

Un evento siempre llega a la conversación **con día, inicio y fin**, porque la barra los exige (o con «todo el día»). Las preguntas de día y horas solo aparecen al reprogramar o al buscar otro momento.

```text
Evento (datos: título, categoría, importancia, satisfacción, día, inicio y fin
        o «todo el día»; queda fijo por defecto)
│
◆ ¿Es de todo el día?
├── Sí → ■ se guarda ese día y bloquea el día completo
└── No → ◆ E2 Revisar el rango (como R, sin el consejo de otra jornada,
          que solo se da a tareas de importancia alta)
          ├── Libre → «Está libre.» + lo de antes y después → [Guardar] → ■
          ├── Se cruza con actividades, o cae en rutina o sueño
          │     ├── [Guardar de todas formas] → ■ conviven
          │     ├── [Mover una de ellas] → «¿Cuál quieres mover?» → M
          │     │     (solo si se cruza con algo que no es un evento fijo)
          │     └── [Otro momento] → «¿Qué día es?» (Hoy, Mañana, Elegir día)
          │           → «¿A qué hora empieza y termina?» (ruedas de inicio y fin)
          │           → [Revisar] → E2
```

```text
M  Mover otra actividad (datos: el evento nuevo con su hora, la actividad a mover)
│
◆ «¿Qué día te gustaría mover «Gimnasio»?» (Hoy, Mañana, Elegir día;
│   «Esta semana» solo si la que se mueve es tarea; nunca «Sin fecha»)
│
├── La que se mueve es una tarea → T1 con ese día (jornada, ubicaciones, hora, revisión)
└── La que se mueve es un evento → ruedas de inicio y fin → E2
│
■ Se guardan las dos: primero la que se movió, luego el evento nuevo a su hora.
  La que se movió cuenta como reprogramada.
```

> «Mover una de ellas» solo aparece si alguna de las actividades que se cruzan **no** es un evento fijo. Un evento fijo nunca se mueve sin que antes se le quite esa condición (ver 8.3).

**Casos de prueba de eventos:**

| # | Escribe | Qué hacer | Qué debe pasar |
| --- | --- | --- | --- |
| E-1 | «Reunión mañana» como evento | Guardar | «Todavía necesitas indicar … la hora de inicio y la hora de fin» |
| E-2 | «Reunión mañana de 9 a 10» | — | «Está libre» con lo de antes y después y el día en el mini calendario |
| E-3 | «Reunión mañana de 3 a 5» | [Guardar de todas formas] | Quedan «Clase» y «Reunión» a la vez |
| E-4 | Lo mismo, con una tarea flexible a las 3 | [Mover una de ellas] → la tarea → [Mañana] → jornada → hora | Se guardan las dos; la tarea queda en el lugar nuevo |
| E-5 | Igual que E-3 | [Otro momento] → [Mañana] → ruedas → [Revisar] | Revisa el nuevo rango |
| E-6 | «Trabajar hoy de 6 a 11», escrito a las 3 p. m. | — | El círculo dice «Hoy 18:00–23:00» |
| E-7 | Evento de todo el día | Guardar | Se guarda sin preguntar nada más |

---

### 8.2 Completar una actividad

```text
Toca el círculo de la tarjeta, o [Completar] / [Asistí] en el detalle
│
◆ ¿Está atrasada? (ver 8.4)
├── Sí → ver 8.4 (primero se aclara qué pasó con ella)
└── No
    │
    ■ Se marca completada al instante (sonido y animación)
    │
    ◆ Ventana «¿Cómo te fue?» (no se cierra tocando afuera)
    │   (datos: tipo, duración prevista, energía de ahora)
    │   · tres caritas: [Superfeliz] [Normal] [Aburrida] (hay que elegir una)
    │   · rueda «¿Cuánto te tomó?»: empieza en «No sé»; de 5 en 5 hasta 55 min,
    │     de 15 en 15 hasta 2 h, luego 2 h 30, 3 h y por horas hasta 15 h
    │   · «Terminada» muestra el gasto en palabras y cambia en vivo
    │
    ├── [No he terminado] / [No asistí] → ■ vuelve a quedar pendiente; no se registra nada
    └── [Terminada] (solo con una carita elegida)
          │
          ■ Se guarda en la actividad:
          │   · cómo terminó (la carita) y su satisfacción real (5, 3 o 1)
          │   · el tiempo real (si no eligió «No sé»)
          │   · la energía antes y después
          ■ Gasto de energía = base × carita
          │   · tarea: 3 %
          │   · evento: 6 % + 2 % por hora de duración (máx. 16 %)
          │   · superfeliz ×1; normal ×1,25; aburrida ×1,5
          ■ La memoria de la categoría suma (ver tabla)
          ■ La hoja dice «¡Bien hecho!» (o «¡Qué bien que fuiste!»); el gasto
          │  vuela al anillo de energía, que crece, brilla y baja
          │
          ◆ ¿Faltan 3 h o menos para dormir, la energía es baja y queda algo hoy?
          ├── Sí → ver 8.7
          └── No → ■
```

**Qué aprende la memoria de la categoría al completar:**

| Dato | Cuándo se suma |
| --- | --- |
| Completadas | Siempre |
| Completadas tarde | Si se terminó después de su límite, o más de 60 minutos después de su fin previsto |
| Duración (estimada frente a real) | Solo si la tarea **tenía duración estimada** y se dio el tiempo real |
| Minutos dedicados | El tiempo real, o el estimado si no se dio |
| Cómo terminó | Una de: bien, igual, cansado |
| Gasto de energía | Siempre; con 3 o más, el promedio pasa a ser el gasto esperado de la categoría |
| Franja en que se hizo | La de la hora en que se completó, no la planificada |
| Satisfacción | La que se indicó al crearla |

**Reabrir.** Tocar de nuevo el círculo de algo completado lo deja pendiente y **resta** de la memoria lo que había sumado.

**Una nota** no tiene botón de completar.

**Casos de prueba:**

| # | Qué hacer | Qué debe pasar |
| --- | --- | --- |
| C-1 | Completar una tarea | «Terminada» está apagado hasta elegir una carita |
| C-2 | Elegir superfeliz y luego aburrida | El botón pasa de «⚡ Gasto leve» a «⚡ Gasto moderado» |
| C-3 | Completar un evento de 1 h como «normal» | «⚡ Gasto alto»: (6 + 2) × 1,25 = 10 % |
| C-3b | Completar un evento de 2 h como «normal» | «⚡ Gasto muy alto»: (6 + 4) × 1,25 = 12,5 % |
| C-4 | Dejar la rueda en «No sé» | En el detalle no aparece tiempo real |
| C-5 | [No he terminado] | La tarea vuelve a pendiente y no cuenta para la racha |
| C-6 | Completar y volver a tocar el círculo | Vuelve a pendiente; en el Perfil la cifra baja |
| C-7 | Abrir el panel de energía antes y después | «Hoy gastaste … en 1 actividad» y la energía bajó lo del gasto |

---

### 8.3 Reprogramar

```text
Detalle de la actividad → [Reprogramar]
(solo si está activa o si quedó como no realizada)
│
◆ ¿Es fija? (los eventos lo son por defecto, y las tareas con «Solo ese día»)
├── Sí → «Es fija. «Clase» no se puede mover. ¿Quieres quitarle esa condición?»
│     ├── [Dejarla como está] → ■ no cambia nada
│     └── [Permitir moverla] → sigue (pasa a flexible)
└── No → sigue
│
◆ La conversación empieza **desde cero**: se olvida el día y la hora actuales
│   (la duración se conserva)
├── Tarea → T0 «¿Para cuándo?» (Hoy, Mañana, Esta semana, Elegir día, Sin fecha)
└── Evento → «¿Qué día es?» → ruedas de inicio y fin (el fin conserva la duración) → E2
│
◆ Al proponer lugares, **el lugar donde ya estaba no se vuelve a ofrecer**
│   (si el hueco empezaba ahí, se corre para después de su horario actual)
│
■ Al guardar:
│   · se recuerda su horario original
│   · cuenta como **reprogramada** en la memoria de la categoría (si no estaba atrasada)
│   ◆ ¿El espacio que dejó libre le sirve a otra tarea?
│     (una tarea flexible, con duración, de importancia media o alta o con límite,
│      que está más tarde o sin hora y cabe ahí; el espacio debe ser futuro)
│     ├── Sí → «Te quedó un espacio libre…» → [Adelantarla] / [Ahora no]
│     └── No → ■
└── Si se cierra la conversación → no cambia nada
```

**Editar el día o la hora en el detalle** también pasa por el algoritmo: al guardar los cambios se abre la conversación con el nuevo horario (si tiene hora, va directo a revisarla, R).

**Casos de prueba:**

| # | Qué hacer | Qué debe pasar |
| --- | --- | --- |
| P-1 | Reprogramar una tarea de hoy a las 4 | Pregunta «¿Para cuándo?»; en hoy, no vuelve a proponer las 4 |
| P-2 | Reprogramar el evento «Clase» | Primero «Es fija…»; con [Dejarla como está] no cambia nada |
| P-3 | Reprogramar una tarea que estaba temprano y había otra importante más tarde | Ofrece adelantar la otra al espacio libre |
| P-4 | Reprogramar y cerrar con la X | Todo queda igual |
| P-5 | Cambiar la hora en el detalle y guardar | Se abre la revisión de esa hora antes de guardar |
| P-6 | Reprogramar dos veces la misma tarea de Estudio | En el Perfil, la categoría muestra 2 reprogramaciones |

---

### 8.4 Actividades atrasadas

**Cuándo una actividad está atrasada.** Desde el **día siguiente** a su fin previsto (o a su día, si no tiene hora), o al día siguiente de su fecha límite. Aparecen en «Por resolver» del inicio, y la hoja lo dice en un globo fijo.

```text
Completar una actividad atrasada
│
◆ «¿Llegaste a realizarla?»
├── [Sí, la hice, pero olvidé marcarla]
│     ■ Completada; la hora de terminado es su fin previsto (o su límite)
│     ■ La memoria la suma como completada (sin ventana de caritas)
├── [No la hice, quiero reagendarla]
│     → la conversación de reprogramar (8.3)
│     ├── Elige un lugar y guarda → ■ queda como **no realizada** en la memoria
│     │                              y vuelve a estar activa en su nuevo horario
│     └── Cierra sin elegir → vuelve la pregunta «¿Llegaste a realizarla?»
│                              (nada cambió)
└── [Ya no necesito hacerla, quiero cancelarla]
      ■ Cancelada; la memoria la suma como cancelada
```

**Casos de prueba:**

| # | Preparar | Qué hacer | Qué debe pasar |
| --- | --- | --- | --- |
| A-1 | Una tarea de ayer sin completar | Abrir el inicio | Está en «Por resolver» y la hoja lo dice con un globo fijo |
| A-2 | La misma | Completar → [Sí, la hice…] | Queda completada sin preguntar caritas |
| A-3 | La misma | [No la hice…] → cerrar la conversación | Vuelve la pregunta; la tarea sigue igual |
| A-4 | La misma | [No la hice…] → elegir lugar | Queda en su nuevo horario; el Perfil cuenta una no realizada |
| A-5 | Una tarea de hoy a las 8 a. m., ya pasada | Completar | **No** es atrasada todavía: abre la ventana normal |

---

### 8.5 Lo que el algoritmo revisa siempre (restricciones)

Estas reglas actúan dentro de todos los árboles anteriores. Sirven para comprobar que nunca se propone algo imposible:

| Regla | Cómo comprobarla |
| --- | --- |
| Nunca propone en horas de sueño | Con el perfil sugerido, ninguna ubicación empieza antes de 6:30 a. m. ni termina después de 11:00 p. m. |
| Nunca propone sobre una rutina | Ninguna ubicación de lunes a viernes cae entre 12:00 y 1:00 p. m. |
| Nunca propone sobre algo con hora y duración | Ninguna ubicación se cruza con «Clase» |
| Nunca propone en el pasado | A las 3:00 p. m., ninguna ubicación de hoy empieza antes |
| Respeta la fecha límite | Con «antes del jueves», ninguna ubicación es del jueves en adelante |
| Una tarea sin duración no bloquea | Otra actividad se puede ubicar justo después de su hora |
| Lo fijo no se mueve solo | Ninguna acción cambia un evento fijo sin la pregunta «Es fija…» |
| La persona puede saltarse lo anterior | «Guardar de todas formas» guarda en sueño, rutina o cruce, y queda registrado |

---

### 8.6 Convertir una nota en tarea

```text
Detalle de la nota → [Planificar]
│
◆ ¿Tiene lo necesario para una tarea? (una nota no trae importancia)
├── No → dice lo que falta («Elige la prioridad.») y resalta el círculo
│        → la persona lo completa en el mismo detalle → [Planificar] de nuevo
└── Sí → la conversación de una tarea sin día: T0 «¿Para cuándo?» (8.1.2)
          → ■ deja de ser nota y queda como tarea
```

| # | Qué hacer | Qué debe pasar |
| --- | --- | --- |
| N-1 | Crear la nota «Llamar a mamá» | No pregunta nada más; aparece en «Notas» |
| N-2 | Abrirla y tocar [Planificar] | «Elige la prioridad.» |
| N-3 | Elegir prioridad baja y [Planificar] | Pregunta «¿Para cuándo?» y al guardar ya no está en «Notas» |

---

### 8.7 Poca energía cerca de la hora de dormir

```text
Se revisa al abrir la app y después de completar algo
│
◆ ¿Se cumplen las cuatro condiciones?
│   1. faltan 3 horas o menos para dormir
│   2. la energía está por debajo de 25 % (baja o muy baja)
│   3. queda hoy al menos una actividad pendiente que no es fija
│   4. hoy no se ha ofrecido todavía
├── No → no dice nada
└── Sí → «Te queda poca energía. ¿Movemos algo para mañana y descansas?»
          «Tu energía es baja (14 %) y aún tienes «Repasar».»
          (sugiere la pendiente de mayor importancia)
          ├── [Tomar un descanso] → abre el panel de energía
          │                         (registrar un descanso suma 8 % cada 30 min)
          ├── [Mover «Repasar»] → la conversación, desde «¿Para cuándo?»
          └── [Sigo como voy] → ■ no cambia nada
```

| # | Preparar | Qué debe pasar |
| --- | --- | --- |
| B-1 | Una tarea flexible para hoy; abrir la app 1 h antes de dormir | Aparece la pregunta una vez |
| B-2 | Cerrar y volver a abrir la app | No vuelve a aparecer ese día |
| B-3 | Lo mismo, pero solo con eventos fijos pendientes | No aparece |
| B-4 | Abrir la app 4 h antes de dormir | No aparece aunque la energía esté baja |

---

### 8.8 La energía que usa el algoritmo

El puntaje y los avisos usan la misma curva. Estos casos comprueban que es la que se ve en el panel:

| # | Preparar | Qué debe pasar |
| --- | --- | --- |
| G-1 | Responder «Normal» en «¿Cómo amaneciste?» | El día empieza en 85 % |
| G-2 | Omitir «¿Cómo amaneciste?» | El día empieza en 100 % |
| G-3 | Abrir el panel en una franja productiva | Dice «Modo Focus» y que baja a la mitad por hora |
| G-4 | Registrar una siesta de 30 min | La energía sube 8 %; con 60 min más, el total no pasa de 16 % ese día |
| G-5 | Planificar algo importante con la tarde ya cargada y la noche libre | La razón menciona la energía de cada ventana en palabras, con el porcentaje entre paréntesis |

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
| **Puntuación ponderada (multicriterio)** | Cada hueco posible recibe una nota de 0 a 10: cada pilar da puntos fijos según una tabla (sección 3.4). |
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

### 3.4 Puntuación: la nota de 0 a 10 por pilares

**Qué hace.** Cada hueco libre recibe una **nota de 0 a 10 con un decimal**. Cada pilar da **puntos fijos según una tabla**, así que cada valor está definido de antemano y la nota se puede explicar suma por suma. El pilar 1 no suma: filtra lo que no cabe.

**Qué se puntúa.** Un **hueco libre**: un día, una jornada y el espacio libre que hay en ella (por ejemplo, «el martes en la tarde, de 3:00 a 5:30»). Si una jornada tiene dos huecos, cada uno lleva su nota. Cuando la persona da una hora exacta, se calcula la nota de esa hora.

| # | Pilar | Máx. | Cómo da los puntos |
| --- | --- | ---: | --- |
| 1 | Disponibilidad (sueño, rutinas, agenda, lo que ya pasó) | filtro | Cabe o no cabe. No suma. |
| 2 | Importancia: qué tan pronto | 1,5 | **Alta:** primer hueco posible 1,5; hoy 1,2; al día siguiente 0,9; después 0,5. **Media:** hoy o mañana 1,0; después 0,6. **Baja:** 0,75 en todas. |
| 3 | Fecha límite | 1,0 | Sin límite: 0,5 en todas. Con límite: dos días antes o más 1,0; el día anterior 0,6; el mismo día 0,3. |
| 4 | Jornada que pidió | 1,5 | Coincide 1,5; otra jornada 0; no pidió ninguna 0,75 en todas. |
| 5 | Energía y franjas productivas | 3,0 | Energía que le quedaría tras el gasto esperado. **Alta**, 70 % o más: 2,0. **Buena**, 50–69 %: 1,5. **Media**, 35–49 %: 1,0. **Baja**, 15–34 %: 0,5. **Muy baja**, menos de 15 %: 0. Suma 1,0 si cae en una franja productiva. |
| 6 | No juntar lo exigente | 1,0 | Nada exigente justo antes ni justo después: 1,0. Justo después de algo exigente: 0,5. Entre dos cosas exigentes: 0,25. Es exigente lo que tiene un gasto esperado de 8 % o más. |
| 7 | Carga del día | 0,75 | Liviano, 2 actividades o menos: 0,75. Normal, 3 o 4: 0,45. Ocupado, 5 o más o 6 h: 0,15. |
| 8 | Historial en esa jornada | 0,75 | Cumple el 70 % o más: 0,75. Entre 40 % y 69 %: 0,45. Menos de 40 %: 0,15. Con menos de 5 registros: 0,4 en todas. |
| 9 | Variedad del día (desempate) | 0,5 | Ese día no hay otra actividad de la misma categoría: 0,5. Ya hay una: 0,25. |
| | **Total** | **10** | |

**Cómo se usa la nota.**

- **La recomendada** es la de mayor nota. Una opción es «posible» si está a menos de 1 punto y «menos conveniente» si está a 1 punto o más.
- **Otra jornada u otra hora** se recomiendan solo si son al menos 1 punto mejores.
- **Si dos empatan,** gana la más temprana.

**Por qué esos valores.** El orden sigue al anteproyecto. El título nombra prioridades, energía, satisfacción y tiempo. El alcance (§4.1) fija como factores determinantes la prioridad, la duración, la energía y la disponibilidad. Los pesos se agrupan en cinco niveles:

| Nivel | Pilares | Puntos | Por qué |
| --- | --- | --- | --- |
| 1 | Energía y franjas | 3,0 (30 %) | Es lo que el proyecto quiere probar (§4.1: «si la incorporación de variables subjetivas como el nivel de energía produce mejoras»). El anteproyecto cita que una tarea exigente en un horario de fatiga dura más y sale peor [5]. Además, es lo único que cambia a lo largo del día, así que es lo que más distingue un hueco de otro. |
| 2 | Importancia y jornada pedida | 1,5 cada uno (15 %) | La prioridad es un factor determinante (§4.1) y la jornada es la intención de la persona. Juntas pesan lo mismo que la energía: la intención gana a una diferencia pequeña de energía, pero no a una grande. |
| 3 | Fecha límite y no juntar lo exigente | 1,0 cada uno (10 %) | La fecha límite casi siempre ya limitó los días; aquí solo afina. No juntar lo exigente evita la fatiga [5]. |
| 4 | Carga del día e historial | 0,75 cada uno (7,5 %) | Afinan entre opciones parecidas. El historial necesita datos y no debe mandar mientras son pocos. |
| 5 | Variedad del día | 0,5 (5 %) | Solo desempata. |

**Dentro de cada pilar** hay tres reglas:

- **Escalones fijos que bajan.** El mejor caso da el máximo y cada escalón da menos.
- **Cuando el pilar no aplica, da la mitad del máximo en todas las opciones.** Así no premia ni castiga por falta de datos y no decide.
- **La importancia baja no tiene escalones,** porque no tiene prisa.

**¿Por qué la satisfacción no es un pilar propio?** Porque es la misma en todos los huecos de una tarea: sumarla aparte daría los mismos puntos a todos y no ayudaría a elegir. Entra por el pilar que más pesa, la energía: lo que aburre (satisfacción 1 o 2) gasta 1,5 veces más, lo neutral (3) 1,25 veces y lo que se disfruta, lo normal. Una tarea aburrida necesita un hueco con más energía, y Moody la manda a las mejores horas. Además, la carita al completar es la satisfacción percibida, que el anteproyecto pide medir (§4.1).

**¿Lo fácil primero o lo exigente primero?** No hay una regla que sirva para todos:

- **Está respaldado** que rendimos mejor en lo exigente durante nuestras horas de más energía, que cambian de persona a persona (el «efecto de sincronía»). Eso lo hace el pilar 5.
- **También** que encadenar cosas exigentes cansa [5]. Eso lo hace el pilar 6.
- **Está dividido** si conviene empezar por lo fácil. Da impulso, pero escoger siempre lo fácil primero baja el rendimiento a largo plazo.

Por eso Moody no impone ninguno de los dos órdenes ni lo pregunta.

**Dónde está.** En `lib/algoritmo/nota_por_pilares.dart`. `PlacementAdvisor` ordena con esta nota los lugares que propone y la usa para comparar una hora elegida con el mejor lugar del día. El puntaje anterior de 0 a 100 (`SlotScorer`) se sigue usando solo para redactar las explicaciones con datos (antes y después, energía, franjas).

### 3.5 La conversación: recomendar dónde, no una hora exacta

**Qué cambió y por qué.** Antes el asesor proponía horas exactas (9:15, 10:00…) que casi nunca coincidían con lo que la persona quería, y mostraba tres opciones de golpe con mucho texto. Ahora funciona como una secretaria: revisa la agenda, pregunta solo lo necesario y **recomienda dónde** ubicar la actividad (el día, la jornada y antes o después de qué). **La hora la elige la persona** con una rueda.

**Las jornadas** se ajustan a las horas despierta de cada persona: la mañana va desde que se levanta hasta las 12:00, la tarde de 12:00 a 7:00 p. m. y la noche desde las 7:00 p. m. hasta la hora de dormir.

#### El orden de los pilares

Los pilares, su orden, sus puntos y por qué pesan lo que pesan están en la sección 3.4. En la conversación se usan así:

- **Disponibilidad** decide qué huecos existen.
- **La fecha** y si se puede mover definen en qué días buscar.
- **La nota de 0 a 10** ordena los huecos y decide cuál va recomendado.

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

1. **¿Tiene día?** Si no: «¿Para cuándo?» con Hoy, Mañana, Esta semana, Elegir día o **Sin fecha**. Sin fecha se guarda como nota, en la sección «Sin fecha» de Notas.
2. **¿Tiene hora?**
   - Sí: revisa esa hora (paso 5).
   - No, y es hoy o mañana: recomienda directamente (paso 3).
   - No, y es un día más lejano: pregunta si se puede mover (paso 4).
3. **La recomendación, sin preguntar antes la jornada.** Moody compara las jornadas que quedan y muestra la mejor primero, por ejemplo «Te recomiendo mañana por la noche», con su nota y su porqué. Las otras jornadas y «Otro día» van en la misma lista. Al elegir una, la persona marca la hora con las ruedas o elige «Sin hora». También puede poner otra hora. Si el día o la hora ya pasaron, no se agenda: se pregunta si la hizo y se registra, sin gastar la energía de hoy. Si ella escribió la jornada («mañana en la tarde»), se respeta; otra se recomienda solo si es al menos 1 punto mejor.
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
- **Comparar con la mejor:** si otra jornada tiene 1 punto o más que la elegida (de 10), se dice con datos. La persona siempre puede quedarse con la suya; solo queda informada.
- **El porqué** de cada ubicación muestra sus hechos y solo los criterios que la distinguen; los que valen igual en todas se agrupan en una línea.

#### 3.5.2 Elegir otro día en el calendario

Cuando la persona elige un día, MoodyDo:

1. describe el día elegido con datos;
2. muestra hasta tres ubicaciones en ese día (jornada y posición), en el mini calendario;
3. la persona toca una, lee su porqué y marca la hora.

> «El miércoles 11 tienes 5 actividades: “Parcial”, “Turno”… En la tarde te queda libre de 4:00 a 6:00, después del Turno.»

#### 3.5.3 Quién eligió el horario

Cada actividad guarda si su horario lo **recomendó MoodyDo**, con la razón que se dio en ese momento, o si lo **eligió la persona**.

En el detalle de algo elegido a mano, si hoy el asesor ve un horario con al menos 1 punto más (de 10), lo muestra: «Si yo lo hubiera elegido, te propondría…», con su porqué. No cambia nada; solo informa.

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
| Completar una tarea | **−3 %** más **−3 % por hora** que tomó, si se sabe (máximo −16 %) |
| Asistir a un evento | **−6 %** más **−2 % por hora** (máximo −16 %) |
| Cómo terminó | Superfeliz ×1; normal ×1,25; aburrida ×1,5 sobre el gasto |
| Descansar | **+8 %** cada 30 minutos, sin tope diario (hasta llegar a 100 %); otro descanso, al gastar 15 % o a las 3 horas, y máximo 1 hora si faltan 3 o menos para dormir |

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

### 3.8 Marcar, sin marcar y atrasadas

La idea es que la persona marque al terminar, para que la carita y el tiempo sean reales. Por eso una actividad pasa por tres momentos:

| Momento | Con hora y eventos | Sin hora | Qué pide al marcar |
| --- | --- | --- | --- |
| A tiempo | Hasta 1 h después de que termina | Todo su día | La carita y el tiempo (y, sin hora, a qué hora la hizo) |
| Sin marcar | Desde 1 h después del fin hasta la medianoche | — | «¿La hiciste?». Si sí: la carita, el tiempo y la hora aproximada |
| Atrasada | Desde las 00:00 del día siguiente | Desde las 00:00 del día siguiente | «¿La hiciste?»: sí, no (reagendarla) o ya no la necesito |

- **Marcada tarde:** cuenta como cumplida y resta energía, pero se lleva aparte para el módulo «Marcar a tiempo».
- **Primero pregunta:** solo si se elige reagendar, Moody recomienda cuándo, desde hoy hasta 7 días.
- **Recordatorio temporal para marcar:**
  - Se activa solo si en 14 días se olvidó marcar el 30 % o más de las actividades con hora (con al menos 10).
  - Avisa 10 minutos después de que termine cada actividad sin marcar.
  - Se apaga solo cuando se marca a tiempo el 85 % o más durante 7 días.
  - Se ve en Notificaciones con la etiqueta «Temporal».
- **«No asistí» a un evento:**
  - «Se canceló» no cuenta en nada.
  - «No pude ir» y «Lo olvidé» cuentan como no realizados.
  - Si se olvidan 2 eventos en 14 días y no hay avisos antes, Moody ofrece uno 30 minutos antes.

### 3.9 Lo que encontré: los módulos de Progreso

**Cuándo habla.** Solo con datos suficientes: 2 días de uso y 5 actividades resueltas (antes 7 y 10: tardaba demasiado en decir algo). Antes dice cuánto falta.

**Cómo es cada módulo.** Tiene una versión «va bien», que felicita, y una «se puede mejorar», que lleva a «Ver qué hacer». Siempre muestra sus cifras.

| Módulo | Qué compara | Cuándo pide mejorar |
| --- | --- | --- |
| Elección de horarios | Lo que se cumple en las horas que elige la persona frente a las que recomienda Moody | Si uno de los dos baja del 70 % |
| Franjas productivas | Dónde completa de verdad frente a las franjas declaradas | Si la franja donde más completa no es una de las suyas |
| Prioridades | El orden de las categorías (la persona lo arma arrastrando) frente al tiempo real que le dedicó a cada una | Si su prioridad n.º 1 no fue la primera en tiempo |
| Lo que se mueve | Cuántas actividades se reprogramaron | Si son el 20 % o más |
| Varias a la vez | Lo que cumple cuando junta actividades frente a cuando no | Si al juntarlas cumple 20 puntos menos |
| Sueño | Cuántas veces planificó en sus horas de sueño | 3 o más en 14 días (también aparece un aviso en el reposo) |
| Marcar a tiempo | A tiempo frente a olvidadas o marcadas tarde | Si no llega al 85 % |
| Duraciones | Lo que tarda frente a lo que planea, por categoría | Con 5 o más tiempos reales y 20 % o más de diferencia |
| Tu registro | Como se planificó, reprogramadas, no realizadas y canceladas | Nunca: es un resumen |

**Prioridades por orden.** Las prioridades ya no son porcentajes, sino un orden (1.º, 2.º, 3.º…). La nota de 0 a 10 no las usaba, así que el algoritmo de ubicación no cambia.

### 3.10 Limpieza de datos antiguos (retención)

**Qué hace.** Una vez al día borra las actividades completadas o canceladas de más de 60 días, solo si ya quedaron en la memoria. Son 60 y no 30 porque Progreso compara los últimos 30 días con los 30 anteriores.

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
| Con agenda | Agendar 3 cosas |
| En marcha | Completar 3 actividades |
| En equipo | Agendar algo donde Moody lo recomendó |
| Buen consejo | Seguir una recomendación de Progreso |
| Semana redonda | Muy bien en el cumplimiento semanal (85 % o más, con 5 actividades) |
| Gran planificación | Muy bien en la calidad de planificación (85 % o más, con 5 actividades) |

Cada logro guarda **el día en que se desbloqueó**. Se celebra en el Home y queda en el historial de notificaciones.

---

### 3.12 Reglas que usan la misma nota por pilares

Todas las decisiones comparan lugares con la nota de 0 a 10. Solo cambia qué se compara:

- **Mejor hora (aviso AV4).** Para una tarea que la persona ubicó a mano, se busca un lugar ese mismo día que sea al menos 1 punto mejor. Nunca para eventos ni para lo fijo.
- **El espacio que queda libre al reprogramar (P3).**
  - Se califican, en ese espacio, las tareas que caben: las que no tienen hora y las que están más tarde en los próximos 7 días.
  - Solo se proponen las que ganan, o quedan igual, al adelantarse.
  - Si una es al menos 1 punto mejor, se recomienda. Si quedan a menos de 1 punto, dice «cualquiera de estas» y, si caben dos juntas, ofrece las dos.
- **Poca energía (EN1).** Para cada actividad de hoy:
  - Se hace hoy si vence hoy o mañana, o si es alta y no hay un lugar mejor antes de su límite.
  - Se propone moverla si hay un lugar al menos 1 punto mejor en los próximos 3 días.
  - La razón dice la regla y las notas, nunca el título. Nada se mueve sin confirmar.
- **Notificaciones.**
  - Cada actividad avisa a su hora. Si la persona quiere, avisa también hasta 2 veces antes; por defecto, «Ninguno».
  - Las tareas del día sin hora avisan a la hora de despertar. Si son más de 3, llegan en una sola notificación.
  - Los domingos a las 19:00 llega una idea de la semana, sacada de lo que conviene mejorar.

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

Cada flujo es un diagrama de árbol que se lee de arriba abajo. Las imágenes están en `docs/flujos/`. Debajo de cada una, plegada, está su fuente en Mermaid: GitHub y los visores de Markdown con Mermaid la dibujan igual, y sirve para editar el diagrama.

| Forma | Color | Significado |
| --- | --- | --- |
| Paralelogramo | Azul | Dónde empieza el flujo y qué datos se tienen |
| Rombo | Ámbar | MoodyDo pregunta o revisa algo; cada flecha es una respuesta |
| Rectángulo | Blanco | Un paso o un mensaje de MoodyDo |
| Óvalo | Verde | Final: se guarda, se cierra o se pasa a otro árbol |

Los nombres cortos enlazan los árboles entre sí: **T0–T3** (preguntas de una tarea), **U** (ubicaciones), **R** (revisar una hora), **E2** (revisar el rango de un evento) y **M** (mover otra actividad). Lo que se escribe entre «» es el texto que muestra la app.

**Reglas que valen en todos los árboles:**

- **Nada se guarda** hasta el último paso. La **X** de la conversación la cierra y la barra conserva el texto y los círculos tal como estaban.
- **Atrás** vuelve a la pregunta anterior, con la respuesta que se había dado.
- **Las jornadas** dependen del sueño de la persona: mañana desde que se levanta hasta las 12:00, tarde de 12:00 a 7:00 p. m., noche de 7:00 p. m. hasta que se acuesta. Solo se ofrecen las que **aún no han pasado** y en las que quedan al menos 15 minutos.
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

![Crear: la barra y los requisitos](flujos/01-crear-barra.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    A[/"Escribe en la barra"/]
    B{"¿Qué tipo?<br/>botón de la izquierda"}
    G["Toca Guardar"]
    V{"¿Falta algo obligatorio?<br/>ver la tabla de requisitos"}
    M["«Todavía necesitas indicar…»<br/>resalta en ámbar el círculo que falta"]
    N(["Nota · ver 8.1.1"])
    T(["Tarea · ver 8.1.2"])
    E(["Evento · ver 8.1.3"])
    A --> B --> G --> V
    V -->|"Sí"| M --> G
    V -->|"No, es nota"| N
    V -->|"No, es tarea"| T
    V -->|"No, es evento"| E
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class A inicio
    class B,V pregunta
    class N,T,E fin
    class G,M paso
```

</details>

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

![Crear una nota](flujos/02-crear-nota.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    A[/"Nota<br/>datos: título"/]
    B{"¿Tiene título?"}
    C["«Cuéntame qué quieres hacer.»"]
    D(["Se guarda como nota<br/>sin pasar por el algoritmo<br/>aparece en «Notas»"])
    A --> B
    B -->|"No"| C
    B -->|"Sí"| D
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class A inicio
    class B pregunta
    class D fin
    class C paso
```

</details>

Una nota **no se completa ni se reprograma**: solo se puede convertir en tarea (ver 8.6).

#### 8.1.2 Tarea

![Crear una tarea (T0 a T3)](flujos/03-crear-tarea.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    S[/"Tarea<br/>título e importancia<br/>categoría y satisfacción si es media o alta<br/>quizá día, hora, duración o límite"/]
    T0{"T0 · ¿Tiene día?"}
    Q{"«¿Para cuándo?»"}
    T1{"T1 · ¿Tiene hora?"}
    T2{"T2 · «Te recomiendo…»<br/>las jornadas que quedan, la mejor primero"}
    T3{"T3 · «¿Se puede hacer antes<br/>o después de ese día?»"}
    UL(["U · de hoy hasta el límite"])
    UW(["U · de hoy al domingo"])
    SF(["Se guarda como nota<br/>sección «Sin fecha» de Notas"])
    R(["R · revisar esa hora"])
    NQ["«Hoy ya no te quedan horas despierto.<br/>¿Otro día?»"]
    UJ(["U · ese día, esa jornada"])
    UD(["U · ese día, todas las jornadas"])
    FIJ["Queda fija en ese día"]
    UA(["U · de hoy a ese día"])
    UB(["U · ese día y los dos siguientes"])
    S --> T0
    T0 -->|"No, pero tiene fecha límite"| UL
    T0 -->|"No"| Q
    T0 -->|"Sí"| T1
    Q -->|"Hoy · Mañana · Elegir día"| T1
    Q -->|"Esta semana"| UW
    Q -->|"Sin fecha"| SF
    T1 -->|"Sí"| R
    T1 -->|"No, y es hoy o mañana"| T2
    T1 -->|"No, y es un día lejano"| T3
    T2 -->|"No queda ninguna"| NQ --> Q
    T2 -->|"Escribió la jornada"| UJ
    T2 -->|"No la escribió"| UD
    T3 -->|"Solo ese día"| FIJ --> T2
    T3 -->|"Antes o ese día"| UA
    T3 -->|"Ese día o después"| UB
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class S inicio
    class T0,Q,T1,T2,T3 pregunta
    class UL,UW,SF,R,UJ,UD,UA,UB fin
    class NQ,FIJ paso
```

</details>

![Ubicaciones (U)](flujos/04-ubicaciones.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    S[/"U · Ubicaciones<br/>tarea, días posibles, quizá una jornada"/]
    H{"¿Hay huecos donde quepa?"}
    OJ{"¿Cabe en otra jornada<br/>de ese día?"}
    OJS["«En la tarde no te queda espacio,<br/>en la noche sí» y la muestra"]
    OD["«…ni en otra jornada de ese día»"]
    NE["«No encuentro espacio en esos días»"]
    OT(["Otro día · vuelve a T0"])
    MC["Hasta 3 ubicaciones en el mini calendario<br/>la mejor brilla<br/>un día: todas de ese día<br/>varios días: nunca dos de la misma jornada"]
    REC{"¿Pidió jornada y otra<br/>es 1 punto o más mejor?"}
    AV["«Aunque te recomendaría la noche…»<br/>y la muestra también"]
    TOCA{"Toca una: ve su porqué<br/>los criterios iguales van en una línea"}
    HORA{"«¿A qué hora?»<br/>rueda dentro del hueco"}
    SH(["Se guarda ese día, sin hora"])
    R(["R · revisar esa hora<br/>viniendo de una ubicación"])
    S --> H
    H -->|"No, con jornada pedida"| OJ
    OJ -->|"Sí"| OJS --> TOCA
    OJ -->|"No"| OD --> OT
    H -->|"No, sin jornada pedida"| NE --> OT
    H -->|"Sí"| MC --> REC
    REC -->|"Sí"| AV --> TOCA
    REC -->|"No"| TOCA
    TOCA -->|"Prefiero otro día"| OT
    TOCA -->|"Elegir este lugar"| HORA
    HORA -->|"Sin hora"| SH
    HORA -->|"Una hora"| R
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class S inicio
    class H,OJ,REC,TOCA,HORA pregunta
    class OT,SH,R fin
    class OJS,OD,NE,MC,AV paso
```

</details>

![Revisar una hora (R)](flujos/05-revisar-hora.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    S[/"R · Revisar una hora<br/>día, hora y duración o tamaño nominal"/]
    C{"¿Qué hay a esa hora?"}
    L{"¿Viene de una<br/>ubicación propuesta?"}
    G1(["Se guarda sin volver a preguntar<br/>«Lo recomendó MoodyDo»"])
    LB["«Está libre» con lo de antes y después"]
    IMP{"¿Otra hora de ese día<br/>es 1 punto o más mejor?"}
    G2(["Se guarda<br/>«Lo elegiste tú»"])
    CON{"«Es importante:<br/>te recomendaría la mañana…»"}
    T2(["T2 con ese día"])
    X{"«A esa hora ya tienes: …»"}
    G3(["Se guardan las dos: conviven"])
    M(["M · mover otra actividad"])
    T0(["T0 · conserva la duración"])
    RS{"«A esa hora tienes tu rutina…»<br/>o «Es tu horario de sueño»"}
    G4(["Se guarda y queda en el<br/>registro de fuera de horario"])
    S --> C
    C -->|"Libre"| L
    L -->|"Sí"| G1
    L -->|"No"| LB --> IMP
    IMP -->|"No"| G2
    IMP -->|"Sí"| CON
    CON -->|"Así está bien"| G2
    CON -->|"Ver otra jornada"| T2
    C -->|"Se cruza con actividades"| X
    X -->|"Guardar de todas formas"| G3
    X -->|"Mover una de ellas<br/>si alguna no es evento fijo"| M
    X -->|"Otro momento"| T0
    C -->|"Rutina o sueño"| RS
    RS -->|"Guardar de todas formas"| G4
    RS -->|"Otro momento"| T0
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class S inicio
    class C,L,IMP,CON,X,RS pregunta
    class G1,G2,T2,G3,M,T0,G4 fin
    class LB paso
```

</details>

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
| T-4 | «Estudiar» | [Sin fecha] | Se guarda como nota, en «Sin fecha» de Notas |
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

![Crear un evento (E2)](flujos/06-crear-evento.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    S[/"Evento<br/>categoría, importancia, satisfacción<br/>día, inicio y fin o todo el día<br/>fijo por defecto"/]
    AD{"¿Es de todo el día?"}
    G1(["Se guarda y bloquea el día"])
    E2{"E2 · Revisar el rango<br/>sin el consejo de otra jornada"}
    L["«Está libre» con lo de antes y después"]
    G2(["Se guarda"])
    X{"Avisa qué hay:<br/>cruce, rutina o sueño"}
    G3(["Se guarda: conviven"])
    M(["M · mover otra actividad"])
    D["«¿Qué día es?»<br/>Hoy · Mañana · Elegir día"]
    TI["«¿A qué hora empieza y termina?»<br/>ruedas de inicio y fin"]
    S --> AD
    AD -->|"Sí"| G1
    AD -->|"No"| E2
    E2 -->|"Libre"| L -->|"Guardar"| G2
    E2 -->|"No está libre"| X
    X -->|"Guardar de todas formas"| G3
    X -->|"Mover una de ellas<br/>si se cruza con algo que no es evento fijo"| M
    X -->|"Otro momento"| D --> TI -->|"Revisar"| E2
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class S inicio
    class AD,E2,X pregunta
    class G1,G2,G3,M fin
    class L,D,TI paso
```

</details>

![Mover otra actividad (M)](flujos/07-mover-otra.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    S[/"M · Mover otra actividad<br/>el evento nuevo con su hora<br/>y la actividad que se mueve"/]
    D["«¿Qué día te gustaría mover X?»<br/>Hoy · Mañana · Elegir día<br/>Esta semana solo si es tarea<br/>nunca Sin fecha"]
    K{"¿Qué se mueve?"}
    T1["T1 con ese día<br/>jornada, ubicación, hora y revisión"]
    TI["Ruedas de inicio y fin · E2"]
    F(["Se guardan las dos:<br/>primero la que se movió<br/>luego el evento nuevo a su hora<br/>la que se movió cuenta como reprogramada"])
    S --> D --> K
    K -->|"Una tarea"| T1 --> F
    K -->|"Un evento"| TI --> F
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class S inicio
    class K pregunta
    class F fin
    class D,T1,TI paso
```

</details>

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

![Completar una actividad](flujos/08-completar.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    A[/"Toca el círculo de la tarjeta<br/>o Completar / Asistí en el detalle"/]
    AT{"¿Está atrasada?"}
    AR(["Ver 8.4"])
    MD["Se marca completada al instante<br/>sonido y animación"]
    V{"Ventana «¿Cómo te fue?»<br/>tres caritas: Superfeliz · Normal · Aburrida<br/>rueda del tiempo real desde «No sé»<br/>no se cierra tocando afuera"}
    PE(["Vuelve a quedar pendiente<br/>no se registra nada"])
    GU["Se guarda en la actividad:<br/>la carita y su satisfacción real 5 · 3 · 1<br/>el tiempo real, salvo «No sé»<br/>la energía antes y después"]
    GA["Gasto = base × carita<br/>tarea 3 % · evento 6 % + 2 % por hora, máx. 16 %<br/>superfeliz ×1 · normal ×1,25 · aburrida ×1,5"]
    ME["La memoria de la categoría suma<br/>ver la tabla de abajo"]
    AN["«¡Bien hecho!» y el gasto vuela<br/>al anillo de energía"]
    BE{"¿Faltan 3 h o menos para dormir,<br/>la energía es baja y queda algo hoy?"}
    E87(["Ver 8.7"])
    FIN(["Fin"])
    A --> AT
    AT -->|"Sí"| AR
    AT -->|"No"| MD --> V
    V -->|"No he terminado / No asistí"| PE
    V -->|"Terminada, con una carita elegida"| GU --> GA --> ME --> AN --> BE
    BE -->|"Sí"| E87
    BE -->|"No"| FIN
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class A inicio
    class AT,V,BE pregunta
    class AR,PE,E87,FIN fin
    class MD,GU,GA,ME,AN paso
```

</details>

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

![Reprogramar](flujos/09-reprogramar.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    A[/"Detalle → Reprogramar<br/>si está activa o quedó no realizada"/]
    FX{"¿Es fija?<br/>eventos por defecto y tareas «Solo ese día»"}
    Q{"«Es fija. ¿Quieres quitarle<br/>esa condición?»"}
    NC(["No cambia nada"])
    ST["Empieza desde cero:<br/>olvida el día y la hora, conserva la duración"]
    TY{"¿Tipo?"}
    T0["T0 · «¿Para cuándo?»<br/>Hoy · Mañana · Esta semana · Elegir día · Sin fecha"]
    ED["«¿Qué día es?» · ruedas de inicio y fin · E2"]
    EX{"Propone lugares<br/>nunca el lugar donde ya estaba"}
    SV["Guarda el horario original<br/>cuenta como reprogramada<br/>si no estaba atrasada"]
    FR{"¿El espacio que dejó libre le sirve a otra tarea?<br/>flexible, con duración, media o alta o con límite,<br/>más tarde o sin hora, y el espacio es futuro"}
    AD(["«Te quedó un espacio libre…»<br/>Adelantarla · Ahora no"])
    FIN(["Fin"])
    A --> FX
    FX -->|"Sí"| Q
    Q -->|"Dejarla como está"| NC
    Q -->|"Permitir moverla"| ST
    FX -->|"No"| ST --> TY
    TY -->|"Tarea"| T0 --> EX
    TY -->|"Evento"| ED --> EX
    EX -->|"Cierra con la X"| NC
    EX -->|"Guarda"| SV --> FR
    FR -->|"Sí"| AD
    FR -->|"No"| FIN
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class A inicio
    class FX,Q,TY,EX,FR pregunta
    class NC,AD,FIN fin
    class ST,T0,ED,SV paso
```

</details>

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

![Actividades atrasadas](flujos/10-atrasadas.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    A[/"Completar una actividad atrasada<br/>desde el día siguiente a su fin o a su límite"/]
    Q{"«¿Llegaste a realizarla?»"}
    D(["Completada, con su fin previsto como hora<br/>la memoria la suma, sin caritas"])
    R["Conversación de reprogramar · 8.3"]
    ND(["Queda como no realizada en la memoria<br/>y activa en su nuevo horario"])
    CN(["Cancelada<br/>la memoria la suma como cancelada"])
    A --> Q
    Q -->|"Sí, la hice, pero olvidé marcarla"| D
    Q -->|"No la hice, quiero reagendarla"| R
    R -->|"Elige un lugar y guarda"| ND
    R -->|"Cierra sin elegir"| Q
    Q -->|"Ya no necesito hacerla"| CN
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class A inicio
    class Q pregunta
    class D,ND,CN fin
    class R paso
```

</details>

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

![Convertir una nota en tarea](flujos/11-nota-a-tarea.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    A[/"Detalle de la nota → Planificar"/]
    V{"¿Tiene lo necesario para una tarea?<br/>una nota no trae importancia"}
    F["Dice lo que falta: «Elige la prioridad.»<br/>y resalta el círculo"]
    E["Lo completa en el mismo detalle"]
    T0["Conversación de una tarea sin día · T0"]
    G(["Deja de ser nota y queda como tarea"])
    A --> V
    V -->|"No"| F --> E --> A
    V -->|"Sí"| T0 --> G
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class A inicio
    class V pregunta
    class G fin
    class F,E,T0 paso
```

</details>

| # | Qué hacer | Qué debe pasar |
| --- | --- | --- |
| N-1 | Crear la nota «Llamar a mamá» | No pregunta nada más; aparece en «Notas» |
| N-2 | Abrirla y tocar [Planificar] | «Elige la prioridad.» |
| N-3 | Elegir prioridad baja y [Planificar] | Pregunta «¿Para cuándo?» y al guardar ya no está en «Notas» |

---

### 8.7 Poca energía cerca de la hora de dormir

![Poca energía cerca de dormir](flujos/12-energia-baja.svg)

<details>
<summary>Fuente del diagrama (Mermaid)</summary>

```mermaid
flowchart TD
    A[/"Al abrir la app<br/>y después de completar algo"/]
    C{"¿Se cumplen las cuatro?<br/>1 · faltan 3 h o menos para dormir<br/>2 · energía por debajo de 25 %<br/>3 · queda algo de hoy que no es fijo<br/>4 · hoy no se ha ofrecido"}
    N(["No dice nada"])
    M{"«Te queda poca energía. ¿Movemos algo<br/>para mañana y descansas?»<br/>sugiere la pendiente más importante"}
    P(["Abre el panel de energía<br/>un descanso suma 8 % cada 30 min"])
    T0(["La conversación desde «¿Para cuándo?»"])
    S(["No cambia nada"])
    A --> C
    C -->|"No"| N
    C -->|"Sí"| M
    M -->|"Tomar un descanso"| P
    M -->|"Mover la pendiente"| T0
    M -->|"Sigo como voy"| S
    classDef inicio fill:#E8F0FF,stroke:#1E6BFF,color:#0B1B3F
    classDef pregunta fill:#FFF6E0,stroke:#E09A00,color:#3A2A00
    classDef fin fill:#E3F8EE,stroke:#0A9E64,color:#06331F
    classDef paso fill:#FFFFFF,stroke:#98A2B3,color:#1F2937
    class A inicio
    class C,M pregunta
    class N,P,T0,S fin
```

</details>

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
| G-4 | Registrar una siesta de 30 min | La energía sube 8 %; con 60 min más, sube 16 % más |
| G-5 | Planificar algo importante con la tarde ya cargada y la noche libre | La razón menciona la energía de cada ventana en palabras, con el porcentaje entre paréntesis |

## Rutinas

Una rutina es una tarea o un evento que se repite. No es un pilar nuevo: cada repetición es una actividad normal y el algoritmo la trata como lo ocupado o lo movible, según sea fija o flexible.

| Regla | Cómo funciona |
| --- | --- |
| Cuánto se prepara y se revisa | Un mes por días de la semana; tres meses por días del mes |
| El día 29, 30 o 31 | En los meses que no lo tienen, el último día |
| Dos rutinas chocan | Se compara su regla en ese tiempo y se decide una vez: «cada martes» o «3 veces en 3 meses» |
| Hora recomendada | La más cercana a la pedida que esté libre en **todos** sus días, entre despertar y dormir, de media en media hora |
| Sin hora común | Se propone mover la otra rutina; si tampoco cabe, no hacerla esos días o dejarlas juntas |
| Choca con algo suelto | Una por una: moverlo (recomendado si no es fijo), no hacer la rutina ese día (recomendado si lo otro es fijo) o dejarlas juntas |
| Cambiar la rutina | Solo cambia de hoy en adelante, y solo las repeticiones que nadie movió ni marcó |

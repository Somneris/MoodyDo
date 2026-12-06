# Requisitos de MoodyDo

Fichas completas de los requisitos funcionales y no funcionales definidos en la fase de diseño del trabajo de grado. El resumen de cada requisito y su verificación están en el documento de la tesis (capítulos 4 y 6).

Cada ficha indica el tipo, la prioridad, la descripción, la entrada, el proceso y la salida. La prioridad es **Alta** cuando el requisito es indispensable para que el algoritmo pueda recomendar, y **Media** cuando mejora la experiencia sin ser condición para ello.

## Requisitos funcionales

### RF-01: Registro de usuarios

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Permitir la creación de cuentas de usuario para acceder al sistema. |
| Entrada | Nombre, Email, Contraseña |
| Proceso | El usuario ingresa sus datos y el sistema valida y registra la información. |
| Salida | Confirmación de registro exitoso |

### RF-02: Inicio de sesión

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Permitir el acceso al sistema mediante credenciales. |
| Entrada | Email, Contraseña |
| Proceso | Validación de credenciales contra la base de datos. |
| Salida | Acceso al sistema o mensaje de error |

### RF-03: Cierre de sesión

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Permitir finalizar la sesión activa. |
| Entrada | Acción del usuario |
| Proceso | Eliminación de sesión activa |
| Salida | Redirección a pantalla de inicio |

### RF-04: Asociación de datos a usuario

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Relacionar toda la información con un usuario específico. |
| Entrada | ID de usuario |
| Proceso | Vinculación mediante claves foráneas |
| Salida | Datos correctamente asociados |

### RF-05: Recuperación de datos

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Cargar información del usuario al iniciar sesión. |
| Entrada | ID de usuario |
| Proceso | Consulta a base de datos |
| Salida | Datos cargados en la aplicación |

### RF-06: Creación de tareas

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Permitir registrar nuevas tareas. |
| Entrada | Título, Duración, Prioridad |
| Proceso | Almacenamiento en base de datos |
| Salida | Tarea creada |

### RF-07: Edición de tareas

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Permitir modificar tareas existentes. |
| Entrada | Datos de tarea |
| Proceso | Actualización en base de datos |
| Salida | Tarea actualizada |

### RF-08: Eliminación de tareas

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Permitir eliminar tareas. |
| Entrada | ID de tarea |
| Proceso | Eliminación del registro |
| Salida | Confirmación |

### RF-09: Registro de eventos

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Permitir registrar eventos con fecha y hora. |
| Entrada | Fecha, Hora, Descripción |
| Proceso | Guardado en base de datos |
| Salida | Evento registrado |

### RF-10: Definición de prioridad

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Permitir asignar prioridad a tareas. |
| Entrada | Nivel de prioridad |
| Proceso | Almacenamiento del valor |
| Salida | Prioridad registrada |

### RF-11: Definición de duración

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Definir duración estimada de tareas. |
| Entrada | Tiempo estimado |
| Proceso | Guardado en base de datos |
| Salida | Duración registrada |

### RF-12: Nivel de satisfacción

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Asignar nivel de satisfacción esperado. |
| Entrada | Nivel |
| Proceso | Registro del valor |
| Salida | Nivel guardado |

### RF-13: Fecha límite

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Definir fecha límite opcional. |
| Entrada | Fecha |
| Proceso | Validación y almacenamiento |
| Salida | Fecha registrada |

### RF-14: Tipo de tarea

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Diferenciar tareas planificadas y notas. |
| Entrada | Tipo |
| Proceso | Clasificación |
| Salida | Tipo asignado |

### RF-15: Visualización de agenda

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Mostrar tareas y eventos organizados. |
| Entrada | Datos del usuario |
| Proceso | Ordenamiento temporal |
| Salida | Agenda visual |

### RF-16: Confirmación de horarios

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Confirmar horarios sugeridos. |
| Entrada | Acción del usuario |
| Proceso | Actualización |
| Salida | Horario confirmado |

### RF-17: Prevención de solapamientos

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Evitar conflictos de horario. |
| Entrada | Nuevos eventos/tareas |
| Proceso | Validación de tiempos |
| Salida | Confirmación o error |

### RF-18: Perfil de energía

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Configurar energía por momentos del día. |
| Entrada | Valores |
| Proceso | Guardado |
| Salida | Perfil actualizado |

### RF-19: Horarios activos

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Definir disponibilidad del usuario. |
| Entrada | Horarios |
| Proceso | Registro |
| Salida | Horarios guardados |

### RF-20: Preferencias

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Configurar categorías y actividades. |
| Entrada | Preferencias |
| Proceso | Almacenamiento |
| Salida | Preferencias guardadas |

### RF-21: Generación de recomendaciones

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Generar sugerencias de tareas. |
| Entrada | Datos del usuario |
| Proceso | Ejecución del algoritmo |
| Salida | Recomendaciones |

### RF-22: Priorización automática

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Ordenar tareas según criterios. |
| Entrada | Variables del sistema |
| Proceso | Evaluación heurística |
| Salida | Lista priorizada |

### RF-23: Actualización dinámica

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Ajustar recomendaciones en tiempo real. |
| Entrada | Cambios en datos |
| Proceso | Re-evaluación |
| Salida | Nueva recomendación |

### RF-24: Registro de tareas completadas

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Guardar tareas finalizadas. |
| Entrada | Acción del usuario |
| Proceso | Registro en historial |
| Salida | Confirmación |

### RF-25: Almacenamiento histórico

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Guardar datos pasados. |
| Entrada | Datos de tareas |
| Proceso | Persistencia |
| Salida | Historial actualizado |

### RF-26: Cálculo de métricas

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Calcular desempeño del usuario. |
| Entrada | Datos históricos |
| Proceso | Cálculo |
| Salida | Métricas generadas |

### RF-27: Sincronización con la nube

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Sincronizar los datos del usuario con la nube. |
| Entrada | Cambios en los datos |
| Proceso | Envío y descarga de los cambios pendientes |
| Salida | Datos iguales en el dispositivo y en la nube |

### RF-28: Uso sin conexión

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Alta |
| Descripción | Permitir usar el sistema sin conexión a internet. |
| Entrada | Acciones del usuario sin red |
| Proceso | Registro local de los cambios |
| Salida | Funcionamiento continuo |

### RF-29: Estado de la sincronización

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito funcional |
| Prioridad | Media |
| Descripción | Informar al usuario si sus datos están sincronizados. |
| Entrada | Estado de la conexión y de la cola de cambios |
| Proceso | Consulta del estado |
| Salida | Indicador visible del estado |

## Requisitos no funcionales

### RNF-01: Tiempo de respuesta

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Garantizar respuestas rápidas en las operaciones del sistema. |
| Entrada | Solicitudes del usuario |
| Proceso | Ejecución de consultas optimizadas |
| Salida | Respuestas en menos de 1 segundo |

### RNF-02: Tiempo de ejecución del algoritmo

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Asegurar que el algoritmo de recomendación sea eficiente. |
| Entrada | Datos del usuario |
| Proceso | Procesamiento heurístico |
| Salida | Resultados en menos de 2 segundos |

### RNF-03: Fluidez de interfaz

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Evitar bloqueos durante la interacción del usuario. |
| Entrada | Interacciones del usuario |
| Proceso | Manejo asíncrono de operaciones |
| Salida | Interfaz fluida |

### RNF-04: Usabilidad

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Garantizar una experiencia simple e intuitiva. |
| Entrada | Interacción del usuario |
| Proceso | Diseño centrado en el usuario |
| Salida | Uso sin dificultad |

### RNF-05: Facilidad de entrada de datos

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Media |
| Descripción | Minimizar el esfuerzo requerido para ingresar información. |
| Entrada | Datos del usuario |
| Proceso | Formularios simplificados |
| Salida | Entrada rápida de datos |

### RNF-06: Aprendizaje del sistema

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Media |
| Descripción | Permitir el uso sin necesidad de capacitación previa. |
| Entrada | Uso del sistema |
| Proceso | Interfaz intuitiva |
| Salida | Adaptación rápida del usuario |

### RNF-07: Seguridad de autenticación

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Proteger el acceso mediante credenciales seguras. |
| Entrada | Datos de autenticación |
| Proceso | Validación segura |
| Salida | Acceso controlado |

### RNF-08: Aislamiento de datos

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Garantizar que los datos de cada usuario sean independientes. |
| Entrada | Solicitudes de datos |
| Proceso | Filtrado por usuario |
| Salida | Datos aislados correctamente |

### RNF-09: Protección de información

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Proteger la información almacenada contra accesos no autorizados. |
| Entrada | Datos sensibles |
| Proceso | Aplicación de medidas de seguridad |
| Salida | Información protegida |

### RNF-10: Disponibilidad offline

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Permitir el uso del sistema sin conexión a internet. |
| Entrada | Uso sin red |
| Proceso | Operación con base de datos local |
| Salida | Funcionamiento continuo |

### RNF-11: Sincronización automática

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Sincronizar datos automáticamente cuando haya conexión. |
| Entrada | Cambios en datos |
| Proceso | Envío y recepción de información |
| Salida | Datos actualizados en la nube |

### RNF-12: Escalabilidad

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Media |
| Descripción | Soportar crecimiento de datos sin pérdida de rendimiento. |
| Entrada | Incremento de información |
| Proceso | Optimización de consultas |
| Salida | Rendimiento estable |

### RNF-13: Adaptabilidad

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Media |
| Descripción | Permitir futuras mejoras y ampliaciones del sistema. |
| Entrada | Nuevos requerimientos |
| Proceso | Diseño flexible |
| Salida | Sistema adaptable |

### RNF-14: Mantenibilidad

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Media |
| Descripción | Facilitar la modificación y mantenimiento del sistema. |
| Entrada | Cambios en código |
| Proceso | Estructura modular |
| Salida | Sistema mantenible |

### RNF-15: Normalización de base de datos

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Mantener una estructura de datos organizada y eficiente. |
| Entrada | Datos almacenados |
| Proceso | Aplicación de reglas de normalización |
| Salida | Base de datos consistente |

### RNF-16: Persistencia de datos

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Garantizar el almacenamiento permanente de la información. |
| Entrada | Datos del usuario |
| Proceso | Guardado en base de datos |
| Salida | Datos persistentes |

### RNF-17: Recuperación ante fallos

| Campo | Detalle |
| --- | --- |
| Tipo | Requisito no funcional |
| Prioridad | Alta |
| Descripción | Recuperar la información ante errores o cierres inesperados. |
| Entrada | Fallos del sistema |
| Proceso | Recuperación de estado |
| Salida | Continuidad del sistema |

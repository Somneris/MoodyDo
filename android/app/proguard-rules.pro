# Notificaciones programadas: el receptor de flutter_local_notifications lee
# con Gson las notificaciones guardadas cuando suena la alarma, también con la
# app cerrada. R8 no debe renombrar ni quitar esas clases.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# flutter_local_notifications stores booked reminders as JSON through Gson,
# which breaks in release builds if generic type information is stripped.
-keepattributes Signature, *Annotation*
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

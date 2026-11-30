# Правила R8 для release-сборки (неделя 14).
# Flutter и плагины добавляют свои consumer-правила автоматически;
# здесь — только то, что нужно нашему коду.

# Platform Channel (MainActivity) вызывается из Dart по имени канала — сохраняем класс.
-keep class kz.almau.reading_tracker.** { *; }

# Crashlytics: читаемые стектрейсы (номера строк и имена исходных файлов).
-keepattributes SourceFile,LineNumberTable
-keep public class * extends java.lang.Exception

# Play Core (deferred components) не используется — подавляем предупреждения R8.
-dontwarn com.google.android.play.core.**

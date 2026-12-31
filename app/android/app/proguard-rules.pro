# Safe R8 / ProGuard keep rules for VeSec (Flutter + Rust/FRB + plugins)

# Flutter wrapper & engine
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Keep VeSec native activities, services, receivers, and method-channel helpers
-keep class org.localsend.localsend_app.** { *; }

# Rust / flutter_rust_bridge / JNA / native JNI bridges
-keep class com.sun.jna.** { *; }
-keep class * implements com.sun.jna.** { *; }
-keepclasseswithmembernames class * {
    native <methods>;
}

# Keep Gson / serialization / reflection attributes
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes Exceptions
-keepattributes InnerClasses
-keepattributes EnclosingMethod
-keepattributes SourceFile,LineNumberTable

# Google ML Kit (on-device translation) & Play Services
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.**

# Foreground service / WorkManager / AndroidX
-keep class com.pravera.flutter_foreground_task.** { *; }
-keep class androidx.work.** { *; }
-keep class androidx.core.app.CoreComponentFactory { *; }

# Common optional warnings
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**

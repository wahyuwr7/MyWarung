# Extra R8 rules for the release build. Flutter and most plugins ship their
# own rules; these cover the rest.

# Bluetooth printer plugin talks to Android Bluetooth classes by name.
-keep class app.web.groons.print_bluetooth_thermal.** { *; }

# Flutter references Play Core for deferred components, which this app
# doesn't use.
-dontwarn com.google.android.play.core.**

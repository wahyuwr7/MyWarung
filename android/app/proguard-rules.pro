# Extra R8 rules for the release build. Flutter and most plugins ship their
# own rules; these cover the rest.

# Bluetooth printer plugin talks to Android Bluetooth classes by name.
-keep class app.web.groons.print_bluetooth_thermal.** { *; }

# Flutter references Play Core for deferred components, which this app
# doesn't use.
-dontwarn com.google.android.play.core.**

# Barcode scanner (mobile_scanner + bundled ML Kit). ML Kit's bundled model
# reads its protobuf classes by reflection; if R8 renames or strips them
# the camera fails to start in release builds only.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_barcode.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_barcode_bundled.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_common.** { *; }
-keep class com.google.android.libraries.barhopper.** { *; }
-keep class com.google.photos.vision.barcode.** { *; }
-keep class dev.steenbakker.mobile_scanner.** { *; }

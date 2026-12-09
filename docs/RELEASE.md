# Building a release APK

## Signing key

Release builds are signed with the key in `android/app/mywarung-release.jks`,
described by `android/key.properties`:

```
storePassword=...
keyPassword=...
keyAlias=mywarung
storeFile=mywarung-release.jks
```

Both files are git-ignored. Keep a safe copy of them: every update of the
app must be signed with the same key, or Android refuses to install it over
the old one. Without them, a release build is signed with the debug key.

## Build

```
flutter build apk --release --target-platform android-arm64
```

Output: `build/app/outputs/flutter-apk/app-release.apk`, arm64-v8a only
(plugin libraries for other ABIs are dropped too, see
`android/app/build.gradle.kts`). R8 minifies code and shrinks resources;
extra rules are in `android/app/proguard-rules.pro`.

The version comes from `version:` in `pubspec.yaml` (`1.0.0+1` is
versionName 1.0.0, versionCode 1). Raise the number after `+` for every
update.

## App icon

Generated from `assets/branding/logo_source.png`:

```
python3 tool/generate_icons.py
```

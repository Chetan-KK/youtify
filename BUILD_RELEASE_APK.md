# Building Lightweight Release APKs (Play-Store Style)

This guide explains how to build small, optimized, smooth release APKs for **Youtify** (matching the per-architecture, R8-shrunk APKs Google Play generates from an `.aab`).

## What Is Already Configured

In [`android/app/build.gradle.kts`](android/app/build.gradle.kts) (`buildTypes.release`):
- `isMinifyEnabled = true` — enables R8 code shrinking, optimization, and obfuscation.
- `isShrinkResources = true` — strips unused Android resources and drawables.
- [`android/app/proguard-rules.pro`](android/app/proguard-rules.pro) — keeps `com.example.youtify.**` native classes (`MainActivity`, `MediaKeepAliveService`).

## Steps to Build the Lightweight APKs

Run this command from the project root (`/home/chetan-kk/Code/flutter/youtify`):

```bash
/home/chetan-kk/flutter/bin/flutter build apk \
  --release \
  --split-per-abi \
  --obfuscate \
  --split-debug-info=build/debug-info
```

### Flags Explained
- `--release`: Compiles Dart with AOT (ahead-of-time) optimization and disables debug overhead for smooth performance.
- `--split-per-abi`: Generates separate small APKs per CPU architecture instead of one large universal APK:
  - `app-arm64-v8a-release.apk` — modern 64-bit Android phones (use this for Motorola Edge 50 Pro and most recent devices).
  - `app-armeabi-v7a-release.apk` — older 32-bit ARM devices.
  - `app-x86_64-release.apk` — 64-bit x86 emulators/tablets.
- `--obfuscate --split-debug-info=build/debug-info`: Shrinks and obfuscates Dart symbol names while saving symbol maps in `build/debug-info/`.

## Output Location

The generated APKs are saved in:
```text
build/app/outputs/flutter-apk/
├── app-arm64-v8a-release.apk
├── app-armeabi-v7a-release.apk
└── app-x86_64-release.apk
```

## Install on a Connected Phone

```bash
/home/chetan-kk/flutter/bin/flutter install --release --use-application-binary=build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```
*(Or copy `app-arm64-v8a-release.apk` to your phone and install it directly.)*

## Optional: Build the `.aab` for Play Store Upload

```bash
/home/chetan-kk/flutter/bin/flutter build appbundle \
  --release \
  --obfuscate \
  --split-debug-info=build/debug-info
```
Output: `build/app/outputs/bundle/release/app-release.aab`

# Release APK 2.0.2 (24) and Android installation

Date: 2026-12-05

## Requested outcome

Build a new release APK containing the current fixes, increase the visible app version and build number, and install it on the connected phone. The user will perform the in-app feature tests.

## Changes

- pubspec.yaml: 2.0.1+23 -> 2.0.2+24.
- Synchronized Runner and reading-widget Xcode app configuration versions to 2.0.2 / 24; test-target independent versions were left unchanged.
- Android Gradle reads the version from Flutter. Generated Android/iOS version metadata now matches 2.0.2 / 24.
- Preserved the current source changes, including EPUB/page/time/streak fixes, Gilroy theme fixes and downloaded-library changes. No backend implementation or historical streak recovery was added in this build task.

## Build and artifact

Command: flutter build apk --release --build-name=2.0.2 --build-number=24

Result: success (assembleRelease 64.7 seconds).

APK: /Users/dadebay/Downloads/Aykitap-2.0.2-build24-release.apk

Source artifact: build/app/outputs/flutter-apk/app-release.apk

Size: 106.2 MiB (Flutter reports approximately 111.3 MB).

SHA-256: 303172ecc1c9c1d8a8deed4a927c4c430467083c950f51420419bc6fd6211a40

Build log: /tmp/aykitap_release_2.0.2_build24.log

The existing release signing configuration uses the local Android debug certificate; signing settings were preserved for this sideloaded customer-test APK. This is a compiled release build, not a Flutter debug build. No store upload was performed.

## Verification

- APK package com.aykitap.aykitap, versionName 2.0.2, versionCode 24.
- Not debuggable; native AOT libapp.so present for arm64-v8a, armeabi-v7a and x86_64.
- APK ZIP integrity passed.
- Gilroy font weights 400, 500, 600, 700 and GilroyRegular alias are bundled. Font bytes match the source files.
- Bundled EPUB JavaScript matches the current source file.
- apksigner verification passed (APK Signature Scheme v2).
- zipalign verification passed with 16 KB page alignment.
- Downloads APK hash matches the built artifact.
- The earlier 60 focused streak/reader automated tests passed before this version-only build task. They were not repeated without a code change.

## Installation

Connected device: Samsung Galaxy A34, SM-A346E, Android 16, serial RFCW504Z11B.

- Stopped the existing Flutter debug run before replacing the installed build.
- Installed the new APK with adb install -r: Success.
- Did not uninstall the app or clear application data.
- Verified installed versionName 2.0.2 and versionCode 24 through dumpsys package.
- Verified that the installed package no longer has the DEBUGGABLE flag.
- Launched MainActivity for the user's manual testing. No books or feature flows were exercised on the phone.

# Releasing MPaint Studio

How to make store builds. Nothing here has been done yet: the app has no
store listings, and the steps below need your own developer accounts and
keys. Keys and passwords never go in this repository (`.gitignore` blocks
the usual files).

## Before the first release

- **App id.** Android uses `dev.mpaint.mpaint_studio` and Apple uses
  `dev.mpaint.mpaintStudio`. Once the app is on Google Play or the App Store
  the id can never change, so pick the final one first. It is usually your
  own domain backwards (for example `com.yourname.mpaintstudio`). Change it
  in `android/app/build.gradle.kts` (`applicationId`), in Xcode (Runner >
  Signing & Capabilities) for iOS, and in `macos/Runner/Configs/AppInfo.xcconfig`.
- **Version.** `version: 0.1.0+1` in `pubspec.yaml`: the part before `+` is
  what people see, the number after it must go up with every upload.
- **Engine.** The app takes the engine from `../mpaint` (a path dependency).
  For a public release the engine repository has to be public too, or the
  engine published to pub.dev, so anyone can build the app.
- **Privacy.** Both stores ask for a privacy policy link. `docs/PRIVACY.md`
  says what the app does with data (nothing leaves the device); its GitHub
  page can be the link.
- **Real devices.** Test on at least one real Android phone and one iPad
  (`docs/TESTING.md`) before uploading.

## Android (Google Play)

1. Make an upload key once, and keep it and its password safe:
   ```
   keytool -genkey -v -keystore ~/mpaint-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Create `android/key.properties` (it is ignored by git):
   ```
   storeFile=/Users/you/mpaint-upload.jks
   storePassword=…
   keyAlias=upload
   keyPassword=…
   ```
   Without this file, release builds are signed with the debug key, which
   Google Play refuses.
3. Build the engine and the bundle:
   ```
   ../mpaint/tool/build_android.sh release
   flutter build appbundle --release
   ```
4. Upload `build/app/outputs/bundle/release/app-release.aab` in the Play
   Console. Turn on Play App Signing when it asks.

## iPhone and iPad (App Store)

Needs a Mac with Xcode and a paid Apple Developer account.

1. `../mpaint/tool/build_ios.sh release`
2. `open ios/Runner.xcworkspace`, pick your team under Runner > Signing &
   Capabilities, and set the bundle id.
3. `flutter build ipa --release`, then upload `build/ios/ipa/*.ipa` with the
   Transporter app or Xcode's Organizer.

## Mac (App Store or direct download)

1. `../mpaint/tool/build_macos.sh release`
2. Set the team in Xcode (`open macos/Runner.xcworkspace`).
3. `flutter build macos --release`. For the Mac App Store, archive and upload
   from Xcode. For a direct download, sign with a Developer ID certificate
   and notarise it, or macOS will warn people when they open it.

## Windows and Linux

- Windows: `mpaint/tool/build_windows.sh` then `flutter build windows
  --release`; the app is the `build/windows/x64/runner/Release` folder. The
  Microsoft Store wants an MSIX package (the `msix` pub package can make
  one).
- Linux: `mpaint/tool/build_linux.sh` then `flutter build linux --release`;
  the app is the `build/linux/x64/release/bundle` folder. Flathub or Snap
  packaging can come later.

The GitHub "Mobile builds" workflow in the engine repository makes test
builds of each (Android on every push; the others when started by hand).
They are signed with debug keys and are only for testing.

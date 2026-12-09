## Why

Version 1.1.24 (App Store, 2026-11-13) closes about half a second after it is opened on iOS 27 phones (owner's
video, 2026-11-13). The app is built with Xcode 27.2 / iOS 27.2 SDK and its `Info.plist` has no
`UIApplicationSceneManifest`. From iOS 27, Apple stops an app built with the iOS 27 SDK at launch when it does not
use the scene life cycle. Flutter adds the scene set-up by itself only when `AppDelegate.swift` is the untouched
template; ours carries the summary speech channel, so Flutter skipped it and only printed a warning. The 1.1.21 to
1.1.23 archives have the same gap.

## What Changes

- `ios/Runner/Info.plist`: add `UIApplicationSceneManifest` (one scene, `FlutterSceneDelegate`, `Main` storyboard),
  as Flutter's own migration writes it.
- `ios/Runner/AppDelegate.swift`: adopt `FlutterImplicitEngineDelegate`; plugin registration, the notification
  centre delegate and the summary speech channel move to `didInitializeImplicitFlutterEngine`.
- Plugin versions that work with scenes (owner chose the full fix, 2026-11-13):
  - `firebase_messaging` 15.2.5 → 16.7.1 and `firebase_core` 3.13.0 → 4.x. 15.2.5 sets itself up from the
    launch notice, which is over before plugins register under scenes, so iOS push would stop.
  - `flutter_barcode_scanner_plus` stays 3.0.8, as a patched local copy in
    `third_party/flutter_barcode_scanner_plus` (`dependency_overrides`). 3.0.8 force-unwraps the app
    delegate's window when it registers, which would crash at launch under scenes; the copy looks the screen up
    from the window scene when a scan starts. 3.0.9 to 3.0.15 on pub.dev were tried and dropped: their Swift
    package does not resolve in Xcode ("outside the package root") and they rewrite the Android scanner.
  - `open_file_ios` 1.0.3 → 1.1.0 (scene fix in 1.0.4, per its change log).
- `ios/Podfile`: the notification extension's `Firebase/Messaging` pod is pinned to 12.19.3, the Firebase iOS
  SDK the app now gets through Swift Package Manager (the app loads the pod frameworks too, so the two must be
  the same version); pods' deployment target 13.0 → 15.0 (Firebase 12 needs it; the app is 15.0 already).
- No screen, API, payload or permission changes. No backend change, no SQL.

## Capabilities

None. No spec-level behaviour changes: this is iOS start-up tooling (`skip_specs: true`). The app must open, and
push, the barcode scanner and file open must work as before.

## Impact

- iOS: start-up path, push registration, scanner and file open need a phone test on iOS 27 and on an older iOS.
- Android: the Firebase upgrade changes the Android Firebase libraries; the Android build must still pass.
- Out of scope: Firebase 17 / Firebase iOS SDK 13 (needs Android minSdk 24), `open_file` 4, other plugin upgrades.

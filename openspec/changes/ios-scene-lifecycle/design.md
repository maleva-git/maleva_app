## Context

- Evidence: App Store lookup shows 1.1.24 released 2026-11-13; the 1.1.24 archive has `DTSDKName iphoneos27.2`
  and no `UIApplicationSceneManifest`. Apple: apps built with the iOS 27 SDK must adopt the scene life cycle or
  they fail to launch on iOS 27. Not seen: the phone's iOS version and its crash log.
- Flutter 3.47.5 `uiscene_migration.dart` migrates only a template `AppDelegate.swift`; ours is customised.

## Decisions

1. **Scene manifest as Flutter writes it**: `UISceneDelegateClassName = FlutterSceneDelegate`, storyboard `Main`,
   `UIApplicationSupportsMultipleScenes = false`. No new Swift file, so no Xcode project file edit.
2. **AppDelegate**: `FlutterImplicitEngineDelegate`. `UNUserNotificationCenter.current().delegate = self` stays in
   `didFinishLaunching` (must be set before launch ends; the app delegate is a `FlutterAppLifeCycleProvider`, so
   firebase_messaging keeps it and gets its calls through it). In `didInitializeImplicitFlutterEngine`:
   `GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)`, then
   the
   `MalevaSummarySpeech` registrar and channel `com.kassapos.maleva/tts` (unchanged name and methods).
3. **Scanner: patched local 3.0.8, no app delegate window override.** The one iOS change is in
   `SwiftFlutterBarcodeScannerPlugin.swift` (`viewController` computed from the connected `UIWindowScene`).
   Android code is the pub.dev 3.0.8, byte for byte. See `MALEVA_PATCH.md` in the copy.
4. **Firebase 16.7.1, not 17**: 16.5 added early notification delegate set-up for scene apps and 16.7.0 registers
   for APNs when scene plugins miss the launch callbacks. 17.x moves to Firebase iOS SDK 13 and Android minSdk 24,
   a bigger step than this fix needs.
5. Dart code unchanged; `flutter analyze` shows no errors with the new versions.
6. **Firebase pod for `ImageNotification` pinned to 12.19.3** to equal the Swift Package Manager version; before,
   both happened to be 11.15.0.

## Affected entry points

`ios/Runner/Info.plist`, `ios/Runner/AppDelegate.swift`, `ios/Podfile`, `ios/Podfile.lock`, `pubspec.yaml`,
`pubspec.lock`. Dart users: `lib/main.dart` and `lib/core/firebase/*` (push), `lib/core/utils/system_helpers.dart`
(scanner), `completed_tab.dart`, `vesselplanningweb_saved_sheet.dart`, `response_pdf.dart` (open file).

## Risks

- Start-up cannot be proven by a build alone; the owner runs the phone test (iOS 27 and an older iOS).
- Push: token registration, foreground notice, tap from closed app (`getInitialMessage`), RTI alarm sound, image
  notices (`ImageNotification` extension follows the Firebase pod version).
- Android build with the newer Firebase libraries (AGP 9 set-up, three gradle fix files kept).

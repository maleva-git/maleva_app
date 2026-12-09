## 1. Plugins

- [x] 1.1 `pubspec.yaml`: `firebase_core` ^4.15.1 (lock 4.15.2), `firebase_messaging` ^16.7.1; lock shows `open_file_ios` 1.1.0
- [x] 1.2 `third_party/flutter_barcode_scanner_plus` (3.0.8 + iOS scene patch) through `dependency_overrides`
- [x] 1.3 `flutter analyze`: no errors (642 existing warnings and hints)

## 2. iOS scene set-up

- [x] 2.1 `ios/Runner/Info.plist`: `UIApplicationSceneManifest` (`plutil -lint` OK)
- [x] 2.2 `ios/Runner/AppDelegate.swift`: `FlutterImplicitEngineDelegate`; registration + speech channel in `didInitializeImplicitFlutterEngine`; notification delegate kept in `didFinishLaunching`
- [x] 2.3 `ios/Podfile`: `Firebase/Messaging` 12.19.3 for `ImageNotification`, pods' deployment target 15.0; `pod install`

## 3. Checks

- [x] 3.1 `flutter build ios --release --no-codesign` passes; built `Info.plist` has the scene manifest (`FlutterSceneDelegate`), SDK iphoneos27.2
- [x] 3.2 `flutter build apk --release` passes
- [ ] 3.3 Owner, on an iOS 27 phone and an older iOS: app opens; push arrives (foreground, background, tap from closed); RTI alarm sound; image notice; barcode scan in Stock Update / Stock Transfer; open a PDF; mail summary read aloud
- [ ] 3.4 Owner, Android: push arrives, barcode scan
- [ ] 3.5 Owner uploads 1.1.25

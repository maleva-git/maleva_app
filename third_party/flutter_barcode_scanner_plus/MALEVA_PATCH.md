# Local copy of flutter_barcode_scanner_plus 3.0.8 (MIT, see LICENSE)

Copied from pub.dev 3.0.8 on 2026-11-13 (without `example/`) and used through `dependency_overrides` in the
app's `pubspec.yaml`. One change, iOS only: `ios/Classes/SwiftFlutterBarcodeScannerPlugin.swift` looks the
screen up from the window scene when a scan starts, instead of force-unwrapping the app delegate's window at
registration (that crashes at launch with the scene life cycle, required from iOS 27).

Why not 3.0.9 to 3.0.15 from pub.dev: their Swift package (`path: "../Classes"`) does not resolve in Xcode
("outside the package root"), and they rewrite the Android scanner. Android here is 3.0.8 unchanged.

Drop this copy when a pub.dev version builds with Swift Package Manager and supports scenes.
See `openspec/changes/ios-scene-lifecycle`.

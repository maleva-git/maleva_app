import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maleva/core/theme/app_theme.dart';

void main() {
  testWidgets('shared screens stay white and blue when the phone is in dark mode (owner 2026-11-24)', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    late ThemeData seen;
    await tester.pumpWidget(MaterialApp(
      home: MalevaThemeScope(child: Builder(builder: (context) {
        seen = Theme.of(context);
        return const SizedBox();
      })),
    ));
    expect(seen.brightness, Brightness.light);
    expect(seen.colorScheme.surface, AppTheme.light().colorScheme.surface);
  });
}

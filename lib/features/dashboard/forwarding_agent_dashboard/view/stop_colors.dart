import 'package:flutter/material.dart';

import '../../../../core/colors/colors.dart' show Accent, accentBg, accentFg, kShadow;
import '../../../../core/theme/palette.dart';
import '../../../../core/theme/tokens.dart';
import '../models/stop_steps.dart';

/// The agent stop card's colours, all from the app's colour code (`core/theme` tokens + palette, `core/colors`
/// accents) — no colour of its own (owner 2026-11-03).
abstract final class StopColors {
  static const card = AppTokens.surfaceCard;
  static const page = AppTokens.surfacePage;
  static const border = AppTokens.surfaceBorder;
  static const chip = AppTokens.surfaceChip;
  static const text = AppTokens.textPrimary;
  static const textMuted = AppTokens.textMuted;
  static const textDim = AppTokens.textDim;
  static const brand = AppTokens.brandPrimary;
  static const brandLight = AppTokens.brandLight;
  static const plate = Palette.blueNavy;
  static const onDark = AppTokens.textOnDark;
  static const pending = AppTokens.statusWarning;
  static const done = AppTokens.statusSuccess;
  static const danger = AppTokens.statusDanger;
  static const shadow = kShadow;
}

/// Pending = the app's warning amber, on the way (sealed / seal broken) = brand blue, done = the app's success green.
Color stepColor(int status) => switch (status) {
      stepDone => StopColors.done,
      stepSealBroken || stepSealedFirst => StopColors.brand,
      _ => StopColors.pending,
    };

/// A light background for a colour (chips, bands): the colour at 10 %.
Color tint(Color c, [double alpha = 0.10]) => c.withValues(alpha: alpha);

Accent _accentOf(String activityType) {
  switch (stopKind(activityType)) {
    case StopKind.seal:
      return Accent.blue;
    case StopKind.breakSeal:
      return Accent.rose;
    case StopKind.sealAndBreak:
      return Accent.purple;
    case StopKind.kClearance:
      final t = activityType.trim().toUpperCase();
      if (t.startsWith('K1')) return Accent.green;
      if (t.startsWith('K2')) return Accent.amber;
      return Accent.teal; // K3, K8
    case StopKind.other:
      return Accent.blue;
  }
}

/// The stop's colour (band, dot, activity name) from the app's accent set: seal blue, break seal rose, seal + break
/// purple, K1 green, K2 amber, K3 / K8 teal; other stops grey.
Color stopAccent(String activityType) =>
    stopKind(activityType) == StopKind.other ? Palette.grey400 : accentFg[_accentOf(activityType)]!;

/// The band behind the activity: the app's light accent background.
Color stopAccentBg(String activityType) =>
    stopKind(activityType) == StopKind.other ? AppTokens.surfacePage : accentBg[_accentOf(activityType)]!;

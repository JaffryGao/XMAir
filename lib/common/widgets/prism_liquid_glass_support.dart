// Adapted from chen08209/prism_ui (GNU GPL v3).
import 'package:flutter/material.dart';

extension PrismColorExtension on Color {
  Color shiftTone(double delta) {
    final hsl = HSLColor.fromColor(this);
    return hsl
        .withLightness((hsl.lightness + delta / 100.0).clamp(0.0, 1.0))
        .toColor();
  }
}

extension PrismContextExtension on BuildContext {
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  Duration motionDuration(Duration base) =>
      MediaQuery.disableAnimationsOf(this) ? Duration.zero : base;
}

abstract final class AppCorner {
  static const double none = 0;
  static const double full = 1000;
}

abstract final class AppRadius {
  static const BorderRadius none = BorderRadius.zero;
  static const BorderRadius full = BorderRadius.all(
    Radius.circular(AppCorner.full),
  );
  static BorderRadius all(double corner) => BorderRadius.circular(corner);
}

abstract final class AppShape {
  static const RoundedSuperellipseBorder none = RoundedSuperellipseBorder();
  static const RoundedSuperellipseBorder full = RoundedSuperellipseBorder(
    borderRadius: AppRadius.full,
  );
  static RoundedSuperellipseBorder all(double corner) =>
      RoundedSuperellipseBorder(borderRadius: AppRadius.all(corner));
  static RoundedSuperellipseBorder of(BorderRadius borderRadius) =>
      RoundedSuperellipseBorder(borderRadius: borderRadius);
}

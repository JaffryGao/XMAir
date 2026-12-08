import 'package:flutter/material.dart';

import '../../common/widgets/liquid_glass_surface.dart';

/// Adaptive vinyl-studio surface backdrop inspired by MD Vinyl:
/// - Light: frosted brushed aluminum / warm matte gallery paper with gentle tint
/// - Dark: deep darkroom slate with restrained ambient halo
/// - OLED: pure black with minimal glow
class VinylAmbientBackdrop extends StatelessWidget {
  const VinylAmbientBackdrop({
    required this.child,
    this.standbyMode = false,
    super.key,
  });

  final Widget child;
  final bool standbyMode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final oled = dark && colors.surface == Colors.black;
    final scope = XMAirAmbientScope.maybeOf(context);
    final primary = scope?.primary ?? colors.primary;
    final secondary = scope?.secondary ?? colors.tertiary;
    final ambient = scope?.ambient ?? colors.primary;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 520);

    if (oled) {
      final glowAlpha = standbyMode ? 0.06 : 0.11;
      return AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: Colors.black,
          gradient: RadialGradient(
            center: const Alignment(0.15, -0.25),
            radius: 1.05,
            colors: [
              ambient.withValues(alpha: glowAlpha),
              secondary.withValues(alpha: glowAlpha * 0.35),
              Colors.black,
            ],
            stops: const [0.0, 0.45, 1.0],
          ),
        ),
        child: child,
      );
    }

    final baseTop = dark ? const Color(0xFF14171D) : const Color(0xFFECEEF1);
    final baseMid = dark ? const Color(0xFF0E1116) : const Color(0xFFE6E8EC);
    final baseBottom = dark
        ? const Color(0xFF090B0F)
        : const Color(0xFFDFE2E7);

    final primaryAlpha = standbyMode
        ? (dark ? 0.13 : 0.07)
        : (dark ? 0.19 : 0.10);
    final secondaryAlpha = standbyMode
        ? (dark ? 0.07 : 0.04)
        : (dark ? 0.12 : 0.07);

    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(primary.withValues(alpha: primaryAlpha), baseTop),
            Color.alphaBlend(
              ambient.withValues(alpha: secondaryAlpha),
              baseMid,
            ),
            Color.alphaBlend(
              secondary.withValues(alpha: secondaryAlpha * 0.85),
              baseBottom,
            ),
          ],
          stops: const [0.0, 0.52, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.28, -0.28),
                    radius: 0.92,
                    colors: [
                      primary.withValues(alpha: dark ? 0.16 : 0.10),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.45, 0.40),
                    radius: 1.05,
                    colors: [
                      secondary.withValues(alpha: dark ? 0.11 : 0.06),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!dark)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.34),
                        Colors.white.withValues(alpha: 0.05),
                        Colors.black.withValues(alpha: 0.04),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

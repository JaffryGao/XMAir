import 'dart:ui' as ui show ImageFilter;

import 'package:flutter/material.dart';

import 'logged_network_image.dart';
import 'prism_liquid_glass.dart';

enum GlassEdge { top, bottom, none }

enum GlassTone {
  /// Floating navigation capsule, mini-player, and primary chrome.
  chrome,

  /// Content cards, list groups, and interactive tiles.
  card,

  /// Small pills, badges, and tab buttons.
  pill,

  /// Full player, sheets, and elevated overlays.
  elevated,
}

/// Multi-layered liquid glass surface with specular rim highlights and soft depth.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    required this.child,
    this.sigma = 18,
    this.edge = GlassEdge.top,
    this.borderRadius,
    this.transparent = false,
    this.tone = GlassTone.chrome,
    this.tintColor,
    this.padding,
    this.enableBlur = true,
    super.key,
  });

  final Widget child;
  final double sigma;
  final GlassEdge edge;
  final BorderRadius? borderRadius;
  final bool transparent;
  final GlassTone tone;
  final Color? tintColor;
  final EdgeInsetsGeometry? padding;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    if (transparent) {
      return padding == null ? child : Padding(padding: padding!, child: child);
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final tint = tintColor ?? colors.primary;

    if (tone == GlassTone.card) {
      final content = padding == null
          ? child
          : Padding(padding: padding!, child: child);
      final cardBody = Material(
        type: MaterialType.transparency,
        child: content,
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          color: dark
              ? colors.surfaceContainerLow
              : Colors.white.withValues(alpha: 0.94),
          borderRadius: borderRadius,
          border: borderRadius == null
              ? null
              : Border.all(
                  color: colors.outlineVariant.withValues(
                    alpha: dark ? 0.20 : 0.36,
                  ),
                  width: 0.7,
                ),
          boxShadow: borderRadius == null
              ? const []
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.16 : 0.035),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: borderRadius == null
            ? cardBody
            : ClipRRect(borderRadius: borderRadius!, child: cardBody),
      );
    }

    final usePrismGlass =
        borderRadius != null &&
        LiquidGlassScope.of(context);

    if (usePrismGlass) {
      final style = switch (tone) {
        GlassTone.chrome || GlassTone.pill => LiquidGlassStyle.pill(colors),
        GlassTone.elevated => LiquidGlassStyle.regular(colors),
        GlassTone.card => LiquidGlassStyle.pill(colors),
      };
      final content = padding == null
          ? child
          : Padding(padding: padding!, child: child);
      return LiquidGlass(
        style: style,
        borderRadius: borderRadius,
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.28 : 0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
        child: content,
      );
    }
    return _buildFallbackGlass(context, theme, colors, dark, tint);
  }

  Widget _buildFallbackGlass(
    BuildContext context,
    ThemeData theme,
    ColorScheme colors,
    bool dark,
    Color tint,
  ) {

    final (
      double baseAlpha,
      double topHighlightAlpha,
      double bottomAlpha,
      double rimAlpha,
      double shadowAlpha,
      double blurSigma,
    ) = switch (tone) {
      GlassTone.chrome => (
        dark ? 0.16 : 0.28,
        dark ? 0.24 : 0.82,
        dark ? 0.24 : 0.34,
        dark ? 0.34 : 0.88,
        dark ? 0.38 : 0.14,
        sigma + 4,
      ),
      GlassTone.card => (
        dark ? 0.24 : 0.58,
        dark ? 0.12 : 0.68,
        dark ? 0.32 : 0.48,
        dark ? 0.16 : 0.68,
        dark ? 0.22 : 0.08,
        enableBlur ? 12.0 : 0.0,
      ),
      GlassTone.pill => (
        dark ? 0.28 : 0.54,
        dark ? 0.16 : 0.74,
        dark ? 0.36 : 0.50,
        dark ? 0.24 : 0.76,
        dark ? 0.20 : 0.08,
        enableBlur ? 14.0 : 0.0,
      ),
      GlassTone.elevated => (
        dark ? 0.28 : 0.44,
        dark ? 0.24 : 0.84,
        dark ? 0.40 : 0.46,
        dark ? 0.32 : 0.86,
        dark ? 0.42 : 0.16,
        sigma + 2,
      ),
    };

    final surfaceBase = Color.alphaBlend(
      tint.withValues(alpha: dark ? 0.08 : 0.04),
      colors.surface,
    );

    final decoration = BoxDecoration(
      color: surfaceBase.withValues(alpha: baseAlpha),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: topHighlightAlpha * (dark ? 0.65 : 0.92)),
          surfaceBase.withValues(alpha: baseAlpha),
          surfaceBase.withValues(alpha: bottomAlpha),
        ],
        stops: const [0.0, 0.32, 1.0],
      ),
      borderRadius: borderRadius,
      border: borderRadius == null
          ? Border(
              top: edge == GlassEdge.top
                  ? BorderSide(
                      color: Colors.white.withValues(alpha: rimAlpha * 0.65),
                      width: 0.9,
                    )
                  : BorderSide.none,
              bottom: edge == GlassEdge.bottom
                  ? BorderSide(
                      color: colors.onSurface.withValues(alpha: dark ? 0.12 : 0.08),
                      width: 0.9,
                    )
                  : BorderSide.none,
            )
          : Border.all(
              color: Colors.white.withValues(alpha: rimAlpha),
              width: 1.0,
            ),
      boxShadow: borderRadius == null
          ? const []
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: shadowAlpha),
                blurRadius: tone == GlassTone.card ? 20 : 30,
                offset: Offset(0, tone == GlassTone.card ? 8 : 12),
              ),
              BoxShadow(
                color: tint.withValues(alpha: dark ? 0.08 : 0.05),
                blurRadius: 18,
                spreadRadius: -4,
              ),
            ],
    );

    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);

    final inner = Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(child: DecoratedBox(decoration: decoration)),
        // Top specular refraction hairline
        Positioned(
          top: 1,
          left: borderRadius == null ? 0 : 14,
          right: borderRadius == null ? 0 : 14,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withValues(alpha: dark ? 0.04 : 0.45),
                    Colors.white.withValues(alpha: dark ? 0.22 : 0.88),
                    Colors.white.withValues(alpha: dark ? 0.04 : 0.45),
                  ],
                ),
                borderRadius: BorderRadius.circular(2),
              ),
              child: const SizedBox(height: 1),
            ),
          ),
        ),
        content,
      ],
    );

    final clipped = ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: enableBlur && blurSigma > 0
          ? BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: inner,
            )
          : inner,
    );

    return clipped;
  }
}

/// Clear liquid-glass lens droplet for sliding tab indicators (no interior blur,
/// sharp edge refraction + specular rim, matching iOS 26 / LiquidGlassTabBar).
class LiquidGlassDroplet extends StatelessWidget {
  const LiquidGlassDroplet({
    required this.tintColor,
    this.borderRadius = 29,
    this.lifted = false,
    super.key,
  });

  final Color tintColor;
  final double borderRadius;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);

    if (LiquidGlassScope.of(context)) {
      if (lifted) {
        return LiquidGlass(
          style: LiquidGlassStyle.lens(colors),
          borderRadius: radius,
          shadows: [
            BoxShadow(
              color: colors.shadow.withValues(alpha: dark ? 0.16 : 0.06),
              blurRadius: 6,
              offset: const Offset(0, 8),
            ),
          ],
          child: const SizedBox.expand(),
        );
      }
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: (dark ? Colors.white : Colors.black).withValues(
            alpha: dark ? 0.11 : 0.065,
          ),
        ),
        child: const SizedBox.expand(),
      );
    }
    return _fallback(dark, radius);
  }

  Widget _fallback(bool dark, BorderRadius radius) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: dark ? 0.22 : 0.72),
            tintColor.withValues(alpha: dark ? 0.32 : 0.18),
            tintColor.withValues(alpha: dark ? 0.16 : 0.08),
          ],
          stops: const [0.0, 0.45, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? 0.38 : 0.88),
          width: 1.0,
        ),
      ),
    );
  }
}

/// Interactive liquid glass card for content items, settings groups, and panels.
class LiquidGlassCard extends StatelessWidget {
  const LiquidGlassCard({
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.padding,
    this.tintColor,
    this.enableBlur = false,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? tintColor;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    final surface = LiquidGlassSurface(
      tone: GlassTone.card,
      borderRadius: borderRadius,
      tintColor: tintColor,
      enableBlur: enableBlur,
      padding: padding,
      child: child,
    );

    if (onTap == null && onLongPress == null) return surface;

    return Material(
      type: MaterialType.transparency,
      borderRadius: borderRadius,
      child: InkWell(
        borderRadius: borderRadius,
        onTap: onTap,
        onLongPress: onLongPress,
        child: surface,
      ),
    );
  }
}

/// Provides resolved ambient colors from the active artwork or appearance theme.
class XMAirAmbientScope extends InheritedWidget {
  const XMAirAmbientScope({
    required this.primary,
    required this.secondary,
    required this.ambient,
    required super.child,
    super.key,
  });

  final Color primary;
  final Color secondary;
  final Color ambient;

  static XMAirAmbientScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<XMAirAmbientScope>();

  @override
  bool updateShouldNotify(covariant XMAirAmbientScope oldWidget) =>
      primary != oldWidget.primary ||
      secondary != oldWidget.secondary ||
      ambient != oldWidget.ambient;
}

/// Ambient atmospheric backdrop for XMAir pages so glass surfaces have depth to refract.
class XMAirBackdrop extends StatelessWidget {
  const XMAirBackdrop({
    required this.child,
    this.accentColor,
    this.secondaryColor,
    super.key,
  });

  final Widget child;
  final Color? accentColor;
  final Color? secondaryColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final oled = dark && colors.surface == Colors.black;
    final scope = XMAirAmbientScope.maybeOf(context);
    final accent = accentColor ?? scope?.ambient ?? colors.primary;
    final secondaryGlow =
        secondaryColor ?? scope?.secondary ?? colors.tertiary;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 520);

    if (oled) {
      return AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: Colors.black,
          gradient: RadialGradient(
            center: const Alignment(-0.5, -0.85),
            radius: 1.3,
            colors: [
              accent.withValues(alpha: 0.16),
              secondaryGlow.withValues(alpha: 0.06),
              Colors.black,
            ],
            stops: const [0.0, 0.42, 1.0],
          ),
        ),
        child: child,
      );
    }

    final base = dark ? const Color(0xFF0A0F14) : const Color(0xFFF3F6F8);
    final secondary = dark ? const Color(0xFF101922) : const Color(0xFFE9F0F2);

    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: dark ? 0.22 : 0.12), base),
            Color.alphaBlend(
              secondaryGlow.withValues(alpha: dark ? 0.10 : 0.06),
              base,
            ),
            secondary,
          ],
          stops: const [0.0, 0.48, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned(
            top: -120,
            right: -80,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withValues(alpha: dark ? 0.28 : 0.18),
                      accent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -100,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: 360,
                height: 360,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      secondaryGlow.withValues(alpha: dark ? 0.22 : 0.14),
                      secondaryGlow.withValues(alpha: 0.0),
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

/// Unified album/track artwork with ambient edge bloom and specular glass rim.
class XMAirArtwork extends StatelessWidget {
  const XMAirArtwork({
    required this.url,
    required this.size,
    this.radius = 16,
    this.circular = false,
    this.glowColor,
    this.glowIntensity = 1.0,
    this.placeholderIcon = Icons.graphic_eq_rounded,
    super.key,
  });

  /// Accepts either a `String?` URL or a `Uri?` instance.
  final Object? url;
  final double size;
  final double radius;
  final bool circular;
  final Color? glowColor;
  final double glowIntensity;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final glow = glowColor ?? colors.primary;
    final effectiveRadius = circular ? size / 2 : radius;
    final borderRadius = BorderRadius.circular(effectiveRadius);

    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            glow.withValues(alpha: dark ? 0.36 : 0.22),
            colors.surfaceContainerHighest,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          placeholderIcon,
          size: size * 0.42,
          color: colors.onSurfaceVariant,
        ),
      ),
    );

    final resolvedUrl = switch (url) {
      Uri uri => uri.toString().trim(),
      String text => text.trim(),
      _ => '',
    };

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cachePx = (size * dpr).round().clamp(48, 1024);
    final Widget image = resolvedUrl.isEmpty
        ? fallback
        : Image(
            image: ResizeImage.resizeIfNeeded(
              cachePx,
              cachePx,
              LoggedNetworkImage(resolvedUrl),
            ),
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => fallback,
          );

    final smallCard = size <= 80;
    return RepaintBoundary(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: glowIntensity <= 0
              ? const []
              : smallCard
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: (dark ? 0.24 : 0.10) * glowIntensity,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [
                  BoxShadow(
                    color: glow.withValues(
                      alpha: (dark ? 0.34 : 0.20) * glowIntensity,
                    ),
                    blurRadius: size * 0.24,
                    spreadRadius: -size * 0.06,
                    offset: Offset(0, size * 0.08),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: (dark ? 0.36 : 0.14) * glowIntensity,
                    ),
                    blurRadius: size * 0.16,
                    offset: Offset(0, size * 0.05),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              image,
              // Specular inner glass rim
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: borderRadius,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: dark ? 0.22 : 0.56),
                      width: 0.9,
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: dark ? 0.14 : 0.22),
                        Colors.transparent,
                        Colors.black.withValues(alpha: dark ? 0.16 : 0.06),
                      ],
                      stops: const [0.0, 0.35, 1.0],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

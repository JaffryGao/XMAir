import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Vernier-caliper inspired precision ruler progress bar with:
/// - Major ticks every 5th mark (taller & brighter) for instant hierarchy
/// - Smooth alpha fade-out at both ends via ShaderMask
/// - Fixed center cursor needle & live tabular time readout
/// - Smooth damped horizontal drag-to-seek
class MagneticRulerProgress extends StatefulWidget {
  const MagneticRulerProgress({
    required this.position,
    required this.duration,
    required this.onSeek,
    required this.formatTime,
    this.onDragStateChanged,
    this.onPreviewChanged,
    this.previewPosition,
    this.enabled = true,
    super.key,
  });

  final double position;
  final double duration;
  final ValueChanged<double> onSeek;
  final String Function(double seconds) formatTime;
  final ValueChanged<bool>? onDragStateChanged;
  final ValueChanged<double?>? onPreviewChanged;
  final double? previewPosition;
  final bool enabled;

  @override
  State<MagneticRulerProgress> createState() => _MagneticRulerProgressState();
}

class _MagneticRulerProgressState extends State<MagneticRulerProgress> {
  double? _dragSeconds;
  int? _lastMajorTick;

  double get _effectiveDuration =>
      widget.duration.isFinite && widget.duration > 0 ? widget.duration : 0;

  double get _currentSeconds {
    final max = _effectiveDuration;
    if (max <= 0) return 0;
    return (_dragSeconds ?? widget.previewPosition ?? widget.position).clamp(
      0.0,
      max,
    );
  }

  void _startDrag() {
    if (!widget.enabled || _effectiveDuration <= 0) return;
    final start = (widget.previewPosition ?? widget.position).clamp(
      0.0,
      _effectiveDuration,
    );
    setState(() {
      _dragSeconds = start;
    });
    widget.onDragStateChanged?.call(true);
    widget.onPreviewChanged?.call(start);
    HapticFeedback.selectionClick();
  }

  void _updateDrag(double deltaPx, double width) {
    if (!widget.enabled) return;
    final max = _effectiveDuration;
    if (max <= 0 || width <= 0) return;
    // Scale drag sensitivity smoothly: 1 full width ≈ 35% of duration (clamped)
    // so short and long audiobooks both feel tactile and precise.
    final windowSeconds = (max * 0.35).clamp(45.0, 480.0);
    final secondsPerPx = windowSeconds / width;
    final next = ((_dragSeconds ?? widget.position) - deltaPx * secondsPerPx)
        .clamp(0.0, max);
    final tickIndex = (next / (windowSeconds / 40)).round();
    if (_lastMajorTick != null && tickIndex != _lastMajorTick && tickIndex % 5 == 0) {
      HapticFeedback.selectionClick();
    }
    _lastMajorTick = tickIndex;
    setState(() {
      _dragSeconds = next;
    });
    widget.onPreviewChanged?.call(next);
  }

  void _endDrag({bool commit = true}) {
    final target = _dragSeconds;
    _lastMajorTick = null;
    setState(() {
      _dragSeconds = null;
    });
    widget.onDragStateChanged?.call(false);
    widget.onPreviewChanged?.call(null);
    if (commit && target != null && _effectiveDuration > 0) {
      widget.onSeek(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final max = _effectiveDuration;
    final current = _currentSeconds;
    final dragging =
        _dragSeconds != null ||
        (widget.previewPosition != null && max > 0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart:
                  widget.enabled && max > 0 ? (_) => _startDrag() : null,
              onHorizontalDragUpdate: widget.enabled && max > 0
                  ? (details) => _updateDrag(details.delta.dx, width)
                  : null,
              onHorizontalDragEnd:
                  widget.enabled && max > 0 ? (_) => _endDrag() : null,
              onHorizontalDragCancel: widget.enabled && max > 0
                  ? () => _endDrag(commit: false)
                  : null,
              child: SizedBox(
                height: 44,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Edge fade-out mask for ruler ticks
                    ShaderMask(
                      shaderCallback: (rect) => const LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Color(0x00FFFFFF),
                          Color(0xEEFFFFFF),
                          Color(0xFFFFFFFF),
                          Color(0xEEFFFFFF),
                          Color(0x00FFFFFF),
                        ],
                        stops: [0.0, 0.16, 0.5, 0.84, 1.0],
                      ).createShader(rect),
                      blendMode: BlendMode.dstIn,
                      child: CustomPaint(
                        size: Size(width, 44),
                        painter: _VernierRulerPainter(
                          progress: max > 0 ? current / max : 0.0,
                          duration: max,
                          tickColor: colors.onSurface,
                          majorColor: colors.primary,
                          dark: dark,
                        ),
                      ),
                    ),
                    // Center precision vernier needle
                    IgnorePointer(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        width: dragging ? 3.0 : 2.2,
                        height: dragging ? 32.0 : 28.0,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: colors.primary,
                          boxShadow: [
                            BoxShadow(
                              color: colors.primary.withValues(
                                alpha: dragging ? 0.55 : 0.35,
                              ),
                              blurRadius: dragging ? 10 : 6,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 2),
        DefaultTextStyle(
          style: (theme.textTheme.bodySmall ?? const TextStyle()).copyWith(
            color: dragging ? colors.primary : colors.onSurfaceVariant,
            fontWeight: dragging ? FontWeight.w600 : FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(widget.formatTime(current)),
              Text(widget.formatTime(max)),
            ],
          ),
        ),
      ],
    );
  }
}

class _VernierRulerPainter extends CustomPainter {
  const _VernierRulerPainter({
    required this.progress,
    required this.duration,
    required this.tickColor,
    required this.majorColor,
    required this.dark,
  });

  final double progress;
  final double duration;
  final Color tickColor;
  final Color majorColor;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width * 0.5;
    final centerY = size.height * 0.5;
    const spacing = 8.0; // 8dp per minor tick
    const totalTicks = 200; // virtual ruler span across 0..100%

    final currentTick = progress * totalTicks;
    final visibleHalfTicks = (size.width / spacing / 2).ceil() + 2;
    final startTick = math.max(0, (currentTick - visibleHalfTicks).floor());
    final endTick = math.min(totalTicks, (currentTick + visibleHalfTicks).ceil());

    final minorPaint = Paint()
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    final majorPaint = Paint()
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    for (var i = startTick; i <= endTick; i++) {
      final dx = centerX + (i - currentTick) * spacing;
      if (dx < -4 || dx > size.width + 4) continue;

      final isMajor = i % 5 == 0;
      final isPassed = i <= currentTick;
      final distRatio = ((dx - centerX).abs() / (size.width * 0.5)).clamp(0.0, 1.0);
      final centerBoost = 1.0 - distRatio * 0.45;

      if (isMajor) {
        final halfH = 11.0 * centerBoost;
        majorPaint.color = (isPassed ? majorColor : tickColor).withValues(
          alpha: (isPassed ? 0.85 : (dark ? 0.52 : 0.44)) * centerBoost,
        );
        canvas.drawLine(
          Offset(dx, centerY - halfH),
          Offset(dx, centerY + halfH),
          majorPaint,
        );
      } else {
        final halfH = 5.5 * centerBoost;
        minorPaint.color = (isPassed ? majorColor : tickColor).withValues(
          alpha: (isPassed ? 0.45 : (dark ? 0.24 : 0.20)) * centerBoost,
        );
        canvas.drawLine(
          Offset(dx, centerY - halfH),
          Offset(dx, centerY + halfH),
          minorPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _VernierRulerPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.duration != duration ||
      oldDelegate.tickColor != tickColor ||
      oldDelegate.majorColor != majorColor ||
      oldDelegate.dark != dark;
}

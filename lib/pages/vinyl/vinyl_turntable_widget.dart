import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../common/widgets/liquid_glass_surface.dart';

/// Material look for the turntable record disc.
enum VinylDiscStyle { tintedCover, classicBlack }

/// Responsive layout mode for the physical sleeve + half-drawn vinyl stage.
enum VinylStageMode { horizontalWide, portraitBalanced, compactLandscape }

/// Plan 2 physical turntable stage:
/// - Left cardboard vinyl sleeve with paper tooth, spine crease & layered shadow
/// - Right half-drawn spinning vinyl disc (classic black or cover-tinted wax)
///   with a non-rotating anisotropic specular sheen overlay
/// - Recessed gimbal base + brushed metal tonearm tracking playback progress
/// - Smooth draw-in / slide-out between paused & playing states
/// - Full platter scrubbing (> 12°), center tap & tonearm tap-to-play
class VinylTurntableWidget extends StatefulWidget {
  const VinylTurntableWidget({
    required this.maxWidth,
    required this.maxHeight,
    required this.coverUrl,
    required this.playing,
    required this.buffering,
    required this.playbackRate,
    required this.duration,
    required this.positionListenable,
    required this.playbackEpoch,
    required this.formatTime,
    required this.onTapCenterOrDisc,
    required this.onSeekCommit,
    this.stageMode = VinylStageMode.portraitBalanced,
    this.discStyle = VinylDiscStyle.tintedCover,
    this.onTapSleeve,
    this.onTapTonearm,
    this.scrubPosition,
    this.onScrubChanged,
    this.standbyMode = false,
    super.key,
  });

  final double maxWidth;
  final double maxHeight;
  final String? coverUrl;
  final bool playing;
  final bool buffering;
  final double playbackRate;
  final double duration;
  final ValueListenable<double> positionListenable;
  final int playbackEpoch;
  final String Function(double seconds) formatTime;
  final VoidCallback onTapCenterOrDisc;
  final VoidCallback? onTapSleeve;
  final VoidCallback? onTapTonearm;
  final void Function(double targetSeconds, int expectedEpoch) onSeekCommit;
  final VinylStageMode stageMode;
  final VinylDiscStyle discStyle;
  final double? scrubPosition;
  final ValueChanged<double?>? onScrubChanged;
  final bool standbyMode;

  @override
  State<VinylTurntableWidget> createState() => _VinylTurntableWidgetState();
}

class _VinylTurntableWidgetState extends State<VinylTurntableWidget>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final ValueNotifier<double> _angle = ValueNotifier<double>(0);
  late final Ticker _ticker;
  Duration? _lastTick;
  double _velocity = 0; // radians per second
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;

  bool _scrubbing = false;
  bool _inCenterDeadZone = false;
  int? _scrubEpoch;
  double? _lastPointerAngle;
  double _accumulatedSweep = 0;
  double? _scrubDraftSeconds;
  double? _scrubStartSeconds;
  int? _lastHapticStep;

  static const double _baseOmega = (2 * math.pi) / 12.0; // ~12s per revolution
  static const double _activationRadians = 12 * math.pi / 180;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick);
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    if (state != AppLifecycleState.resumed) {
      _cancelScrub();
    }
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant VinylTurntableWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playbackEpoch != widget.playbackEpoch) {
      _cancelScrub();
    }
    _syncTicker();
  }

  bool get _shouldSpin =>
      _lifecycle == AppLifecycleState.resumed &&
      widget.playing &&
      !widget.buffering &&
      !_scrubbing;

  void _syncTicker() {
    if (!mounted) return;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnim) {
      if (_ticker.isActive) _ticker.stop();
      _velocity = 0;
      _lastTick = null;
      return;
    }
    if (_shouldSpin || _velocity > 0.002) {
      if (!_ticker.isActive) {
        _lastTick = null;
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
      _lastTick = null;
    }
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == null) {
      _lastTick = elapsed;
      return;
    }
    final dt = ((elapsed - _lastTick!).inMicroseconds / 1000000.0).clamp(
      0.0,
      0.05,
    );
    _lastTick = elapsed;
    if (dt <= 0) return;

    final rateFactor = (0.70 + widget.playbackRate.clamp(0.5, 3.0) * 0.30);
    final targetVelocity = _shouldSpin ? _baseOmega * rateFactor : 0.0;
    final tau = _shouldSpin ? 0.16 : 0.24;
    final alpha = 1 - math.exp(-dt / tau);
    _velocity += (targetVelocity - _velocity) * alpha;

    if (!_shouldSpin && _velocity < 0.003) {
      _velocity = 0;
      _ticker.stop();
      _lastTick = null;
      return;
    }

    _angle.value = (_angle.value + _velocity * dt) % (2 * math.pi);
  }

  double get _effectiveDuration =>
      widget.duration.isFinite && widget.duration > 0 ? widget.duration : 0;

  double _pointerAngle(Offset localPosition, Offset center) {
    final dx = localPosition.dx - center.dx;
    final dy = localPosition.dy - center.dy;
    return math.atan2(dy, dx);
  }

  static double _normalizeDeltaAngle(double delta) {
    var d = delta;
    while (d > math.pi) {
      d -= 2 * math.pi;
    }
    while (d < -math.pi) {
      d += 2 * math.pi;
    }
    return d;
  }

  void _onPanStart(DragStartDetails details, double discSize) {
    if (widget.standbyMode || _effectiveDuration <= 0) return;
    final center = Offset(discSize * 0.5, discSize * 0.5);
    final radius = discSize * 0.5;
    final dist = (details.localPosition - center).distance;
    if (dist < radius * 0.22 || dist > radius * 1.04) {
      _inCenterDeadZone = true;
      return;
    }
    _inCenterDeadZone = false;
    _scrubEpoch = widget.playbackEpoch;
    _lastPointerAngle = _pointerAngle(details.localPosition, center);
    _accumulatedSweep = 0;
    _scrubStartSeconds = widget.positionListenable.value.clamp(
      0.0,
      _effectiveDuration,
    );
    _scrubDraftSeconds = null;
    _lastHapticStep = null;
  }

  void _onPanUpdate(DragUpdateDetails details, double discSize) {
    if (_inCenterDeadZone ||
        _scrubEpoch != widget.playbackEpoch ||
        _lastPointerAngle == null ||
        _effectiveDuration <= 0) {
      return;
    }
    final center = Offset(discSize * 0.5, discSize * 0.5);
    final nextAngle = _pointerAngle(details.localPosition, center);
    final delta = _normalizeDeltaAngle(nextAngle - _lastPointerAngle!);
    _lastPointerAngle = nextAngle;
    _accumulatedSweep += delta;

    if (!_scrubbing) {
      if (_accumulatedSweep.abs() < _activationRadians) return;
      _scrubbing = true;
      _velocity = 0;
      _syncTicker();
      HapticFeedback.selectionClick();
    }

    _angle.value = (_angle.value + delta) % (2 * math.pi);

    final secondsPerTurn = (_effectiveDuration * 0.08).clamp(24.0, 60.0);
    final effectiveSweep =
        _accumulatedSweep -
        (_accumulatedSweep.sign * _activationRadians);
    final offsetSeconds = (effectiveSweep / (2 * math.pi)) * secondsPerTurn;
    final nextSeconds = ((_scrubStartSeconds ?? 0) + offsetSeconds).clamp(
      0.0,
      _effectiveDuration,
    );
    _scrubDraftSeconds = nextSeconds;
    widget.onScrubChanged?.call(nextSeconds);

    final hapticStep = (effectiveSweep / (10 * math.pi / 180)).round();
    if (_lastHapticStep != null && hapticStep != _lastHapticStep) {
      HapticFeedback.selectionClick();
    }
    _lastHapticStep = hapticStep;
  }

  void _onPanEnd(DragEndDetails details) {
    if (_inCenterDeadZone) {
      _inCenterDeadZone = false;
      return;
    }
    final wasScrubbing = _scrubbing;
    final target = _scrubDraftSeconds;
    final epoch = _scrubEpoch;
    _resetScrubState();
    _syncTicker();
    if (wasScrubbing &&
        target != null &&
        epoch != null &&
        epoch == widget.playbackEpoch) {
      widget.onSeekCommit(target, epoch);
    }
  }

  void _cancelScrub() {
    if (!_scrubbing && _lastPointerAngle == null && _scrubDraftSeconds == null) {
      return;
    }
    _resetScrubState();
    _syncTicker();
  }

  void _resetScrubState() {
    _scrubbing = false;
    _inCenterDeadZone = false;
    _scrubEpoch = null;
    _lastPointerAngle = null;
    _accumulatedSweep = 0;
    _scrubDraftSeconds = null;
    _scrubStartSeconds = null;
    _lastHapticStep = null;
    widget.onScrubChanged?.call(null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _angle.dispose();
    super.dispose();
  }

  Color _computeRecordTint(Color primary, Color ambient, bool dark) {
    final base = Color.lerp(primary, ambient, 0.35) ?? primary;
    final hsl = HSLColor.fromColor(base);
    final sat = hsl.saturation.clamp(0.38, 0.84);
    final light = dark
        ? hsl.lightness.clamp(0.36, 0.56)
        : hsl.lightness.clamp(0.38, 0.58);
    return hsl.withSaturation(sat).withLightness(light).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final scope = XMAirAmbientScope.maybeOf(context);
    final primaryColor = scope?.primary ?? colors.primary;
    final ambientColor = scope?.ambient ?? colors.primary;
    final tintColor = _computeRecordTint(primaryColor, ambientColor, dark);

    // Determine visible disc ratio according to layout width & mode
    final double visibleDiscRatio;
    switch (widget.stageMode) {
      case VinylStageMode.horizontalWide:
        visibleDiscRatio = 0.78;
      case VinylStageMode.compactLandscape:
        visibleDiscRatio = 0.62;
      case VinylStageMode.portraitBalanced:
        visibleDiscRatio = widget.maxWidth >= 460 ? 0.72 : 0.58;
    }

    // Reserve gentle margin for tonearm base overhang at top/right & drop shadow at bottom
    const double armTopAllowanceRatio = 0.08;
    const double armRightAllowanceRatio = 0.08;
    const double discToSleeveRatio = 0.94;

    final widthFactor =
        1.0 + visibleDiscRatio * discToSleeveRatio + armRightAllowanceRatio;
    final heightFactor = 1.0 + armTopAllowanceRatio + 0.05;

    final availW = math.max(220.0, widget.maxWidth - 8);
    final availH = math.max(150.0, widget.maxHeight - 8);

    final double sleeveSize = math
        .min(availW / widthFactor, availH / heightFactor)
        .clamp(124.0, 380.0);
    final double discSize = sleeveSize * discToSleeveRatio;
    final double stageWidth =
        sleeveSize +
        discSize * visibleDiscRatio +
        sleeveSize * armRightAllowanceRatio;
    final double stageHeight = sleeveSize * heightFactor;

    final double sleeveLeft = 0;
    final double sleeveTop = sleeveSize * armTopAllowanceRatio;
    final double discTop = sleeveTop + (sleeveSize - discSize) * 0.5;
    final double drawnLeft = sleeveSize - discSize * (1.0 - visibleDiscRatio);
    final double retractedDelta =
        (widget.playing && !widget.buffering) ? 0.0 : -sleeveSize * 0.055;
    final double discLeft = drawnLeft + retractedDelta;

    final double labelSize = discSize * 0.378;
    final double centerHoleSize = math.max(7.5, discSize * 0.036);

    final Widget discImage = widget.discStyle == VinylDiscStyle.classicBlack
        ? Image.asset(
            'assets/vinyl/vinyl_disc_black.png',
            width: discSize,
            height: discSize,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          )
        : ColorFiltered(
            colorFilter: ColorFilter.mode(tintColor, BlendMode.modulate),
            child: Image.asset(
              'assets/vinyl/vinyl_disc_tinted.png',
              width: discSize,
              height: discSize,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
            ),
          );

    final staticPlatter = RepaintBoundary(
      child: SizedBox(
        width: discSize,
        height: discSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            discImage,
            // Authentic center record label circle
            Container(
              width: labelSize,
              height: labelSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dark
                    ? const Color(0xFF1D2026)
                    : const Color(0xFFF6F5F1),
                border: Border.all(
                  color: (dark ? Colors.white : Colors.black).withValues(
                    alpha: dark ? 0.14 : 0.08,
                  ),
                  width: 0.8,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: XMAirArtwork(
                url: widget.coverUrl,
                size: labelSize,
                circular: true,
                glowIntensity: 0.0,
              ),
            ),
            // Center spindle hole
            Container(
              width: centerHoleSize,
              height: centerHoleSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dark
                    ? const Color(0xFF121418)
                    : const Color(0xFFDDE0E5),
                border: Border.all(
                  color: Colors.black.withValues(alpha: dark ? 0.55 : 0.22),
                  width: 0.8,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final rotatingPlatter = ClipRect(
      child: RepaintBoundary(
        child: ValueListenableBuilder<double>(
          valueListenable: _angle,
          child: staticPlatter,
          builder: (context, angle, child) {
            return Transform.rotate(angle: angle, child: child);
          },
        ),
      ),
    );

    // Tonearm placement: pivot sits neatly near the top-right edge of drawn disc
    final double armWidth = discSize * 0.275;
    final double armHeight = armWidth * (680.0 / 280.0);
    final double baseSize = discSize * 0.255;
    final double pivotOffsetX = armWidth * 0.50;
    final double pivotOffsetY = armHeight * 0.145;
    // Pivot point anchored relative to drawn disc bounds (at fully drawn position)
    final double pivotCenterX = drawnLeft + discSize * 0.86;
    final double pivotCenterY = discTop + discSize * 0.11;

    final String baseAsset = dark
        ? 'assets/vinyl/tonearm_base_dark.png'
        : 'assets/vinyl/tonearm_base_light.png';
    final String armAsset = dark
        ? 'assets/vinyl/tonearm_arm_dark.png'
        : 'assets/vinyl/tonearm_arm_light.png';

    final tonearmGroup = ValueListenableBuilder<double>(
      valueListenable: widget.positionListenable,
      builder: (context, livePos, _) {
        final max = _effectiveDuration;
        final current = widget.scrubPosition ?? livePos;
        final progress = max > 0 ? (current / max).clamp(0.0, 1.0) : 0.0;
        final engaged = widget.playing && !widget.buffering;
        // Rest angle just outside the disc rim; engaged tracks inward across visible grooves
        final targetAngle = engaged ? (0.31 + progress * 0.18) : 0.015;

        return SizedBox(
          width: armWidth,
          height: armHeight,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: targetAngle),
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            builder: (context, angle, child) {
              return Transform.rotate(
                alignment: const Alignment(0.0, -0.71),
                angle: angle,
                child: child,
              );
            },
            child: Image.asset(
              armAsset,
              width: armWidth,
              height: armHeight,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
            ),
          ),
        );
      },
    );

    // Physical cardboard album sleeve on the left
    final sleeveCard = Container(
      width: sleeveSize,
      height: sleeveSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.52 : 0.24),
            blurRadius: sleeveSize * 0.09,
            spreadRadius: -sleeveSize * 0.02,
            offset: Offset(sleeveSize * 0.012, sleeveSize * 0.038),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.28 : 0.12),
            blurRadius: sleeveSize * 0.025,
            offset: Offset(0, sleeveSize * 0.01),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(
          fit: StackFit.expand,
          children: [
            XMAirArtwork(
              url: widget.coverUrl,
              size: sleeveSize,
              radius: 6,
              glowIntensity: 0.0,
            ),
            IgnorePointer(
              child: Image.asset(
                'assets/vinyl/sleeve_paper_overlay.png',
                width: sleeveSize,
                height: sleeveSize,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ],
        ),
      ),
    );

    return SizedBox(
      width: stageWidth,
      height: stageHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 1. Half-drawn spinning vinyl disc + non-rotating anisotropic specular sheen
          AnimatedPositioned(
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            left: discLeft,
            top: discTop,
            width: discSize,
            height: discSize,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.standbyMode ? null : widget.onTapCenterOrDisc,
              onPanStart: widget.standbyMode
                  ? null
                  : (details) => _onPanStart(details, discSize),
              onPanUpdate: widget.standbyMode
                  ? null
                  : (details) => _onPanUpdate(details, discSize),
              onPanEnd: widget.standbyMode ? null : _onPanEnd,
              onPanCancel: widget.standbyMode ? null : _cancelScrub,
              child: Container(
                width: discSize,
                height: discSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: dark ? 0.50 : 0.22),
                      blurRadius: discSize * 0.11,
                      spreadRadius: -discSize * 0.03,
                      offset: Offset(discSize * 0.018, discSize * 0.032),
                    ),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    rotatingPlatter,
                    IgnorePointer(
                      child: Image.asset(
                        'assets/vinyl/vinyl_sheen_static.png',
                        width: discSize,
                        height: discSize,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 2. Recessed tonearm gimbal base
          Positioned(
            left: pivotCenterX - baseSize * 0.5,
            top: pivotCenterY - baseSize * 0.5,
            width: baseSize,
            height: baseSize,
            child: IgnorePointer(
              child: Image.asset(
                baseAsset,
                width: baseSize,
                height: baseSize,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),

          // 3. Physical album sleeve resting on the left (covers left edge of vinyl)
          Positioned(
            left: sleeveLeft,
            top: sleeveTop,
            width: sleeveSize,
            height: sleeveSize,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.standbyMode
                  ? null
                  : (widget.onTapSleeve ?? widget.onTapCenterOrDisc),
              child: sleeveCard,
            ),
          ),

          // 4. Precision brushed metallic tonearm (tappable to play/pause)
          Positioned(
            left: pivotCenterX - pivotOffsetX,
            top: pivotCenterY - pivotOffsetY,
            width: armWidth,
            height: armHeight,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: widget.standbyMode ? null : widget.onTapTonearm,
              child: RepaintBoundary(child: tonearmGroup),
            ),
          ),

          // 5. Scrubbing preview floating pill
          if (_scrubbing && _scrubDraftSeconds != null)
            Positioned(
              top: 4,
              left: 0,
              right: 0,
              child: Center(
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: (dark ? Colors.black : Colors.white).withValues(
                        alpha: 0.88,
                      ),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: primaryColor.withValues(alpha: 0.42),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: Builder(
                      builder: (context) {
                        final delta =
                            _scrubDraftSeconds! - (_scrubStartSeconds ?? 0);
                        final sign = delta >= 0 ? '+' : '-';
                        final deltaStr = '$sign${widget.formatTime(delta.abs())}';
                        return Text(
                          '$deltaStr  ·  ${widget.formatTime(_scrubDraftSeconds!)} / ${widget.formatTime(_effectiveDuration)}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: colors.onSurface,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

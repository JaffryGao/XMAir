import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../common/widgets/app_header.dart';
import '../../common/widgets/prism_liquid_glass.dart';
import '../../models/xmly_models.dart';
import '../../services/android_platform.dart';
import '../../services/app_runtime.dart';
import '../player_queue_panel.dart';
import 'vinyl_ambient_backdrop.dart';
import 'vinyl_control_island.dart';
import 'vinyl_manuscript_overlay.dart';
import 'vinyl_turntable_widget.dart';

/// Full-screen audiobook vinyl immersive mode (Plan 2: Physical Sleeve + Half-Drawn Vinyl):
/// Adapts seamlessly across all 4 device orientations:
/// 1. Phone portrait (w < 600, h >= w)
/// 2. Phone landscape (w > h, h < 520) — zero-scroll one-screen dual pane
/// 3. Tablet portrait (w >= 600, h >= w) — editorial gallery layout
/// 4. Tablet landscape (w >= 700, h >= 520, w > h) — flagship dual-pane studio
/// Also supports OLED-safe desk standby mode & instant tinted/black record toggle.
class VinylImmersiveView extends StatefulWidget {
  const VinylImmersiveView({
    required this.runtime,
    required this.track,
    required this.creatorAlbum,
    required this.manuscript,
    required this.manuscriptLoading,
    required this.manuscriptError,
    required this.busy,
    required this.cancelling,
    required this.errorText,
    required this.formatTime,
    required this.onDismiss,
    required this.onSwitchStandard,
    required this.onOpenSettings,
    required this.onOpenAlbum,
    required this.onOpenQueueSheet,
    required this.onPlayPause,
    required this.onSeekCommit,
    required this.onRetryManuscript,
    required this.onAddBookmark,
    required this.onAct,
    this.standbyModeListenable,
    this.manuscriptVisibleListenable,
    super.key,
  });

  final AppRuntime runtime;
  final Track? track;
  final Album? creatorAlbum;
  final String? manuscript;
  final bool manuscriptLoading;
  final String? manuscriptError;
  final bool busy;
  final bool cancelling;
  final String? errorText;
  final String Function(double seconds) formatTime;
  final VoidCallback onDismiss;
  final VoidCallback onSwitchStandard;
  final VoidCallback onOpenSettings;
  final ValueChanged<String> onOpenAlbum;
  final VoidCallback onOpenQueueSheet;
  final VoidCallback onPlayPause;
  final void Function(double targetSeconds, {int? expectedEpoch}) onSeekCommit;
  final VoidCallback onRetryManuscript;
  final VoidCallback onAddBookmark;
  final Future<void> Function(Future<void> Function()) onAct;
  final ValueNotifier<bool>? standbyModeListenable;
  final ValueNotifier<bool>? manuscriptVisibleListenable;

  @override
  State<VinylImmersiveView> createState() => _VinylImmersiveViewState();
}

class _VinylImmersiveViewState extends State<VinylImmersiveView>
    with WidgetsBindingObserver {
  final ValueNotifier<double?> _scrubPosition = ValueNotifier<double?>(null);
  late final ValueNotifier<bool> _standby =
      widget.standbyModeListenable ?? ValueNotifier<bool>(false);
  late final ValueNotifier<bool> _showManuscript =
      widget.manuscriptVisibleListenable ?? ValueNotifier<bool>(false);
  VinylDiscStyle _discStyle = VinylDiscStyle.tintedCover;
  int _tabletRightTab = 0; // 0: manuscript, 1: queue
  Timer? _clockTimer;
  Timer? _burnInTimer;
  DateTime _now = DateTime.now();
  int _burnInStep = 0;
  bool _keepScreenActive = false;

  static const _burnInOffsets = <Offset>[
    Offset(0, 0),
    Offset(3, -2),
    Offset(4, 2),
    Offset(0, 4),
    Offset(-3, 2),
    Offset(-4, -2),
    Offset(0, -4),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _standby.addListener(_onStandbyChanged);
    widget.runtime.addListener(_onRuntimeChanged);
    _onStandbyChanged();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _releaseKeepScreenAndUi();
    } else if (_standby.value) {
      _applyStandbySystemUi();
    }
  }

  void _onRuntimeChanged() {
    if (!mounted) return;
    final player = widget.runtime.player;
    if (_standby.value && !player.playing && !player.loading && player.error == null) {
      if (_keepScreenActive && !player.playing) {
        _releaseKeepScreenAndUi(keepStandbyOverlay: true);
      }
    }
  }

  void _onStandbyChanged() {
    if (!mounted) return;
    if (_standby.value) {
      _now = DateTime.now();
      _clockTimer?.cancel();
      _clockTimer = Timer.periodic(const Duration(seconds: 20), (_) {
        if (!mounted) return;
        final next = DateTime.now();
        if (next.minute != _now.minute || next.hour != _now.hour) {
          setState(() => _now = next);
        }
      });
      _burnInTimer?.cancel();
      _burnInTimer = Timer.periodic(const Duration(seconds: 60), (_) {
        if (!mounted) return;
        setState(() => _burnInStep = (_burnInStep + 1) % _burnInOffsets.length);
      });
      _applyStandbySystemUi();
    } else {
      _clockTimer?.cancel();
      _clockTimer = null;
      _burnInTimer?.cancel();
      _burnInTimer = null;
      _burnInStep = 0;
      _releaseKeepScreenAndUi();
    }
    setState(() {});
  }

  void _applyStandbySystemUi() {
    if (!_keepScreenActive) {
      _keepScreenActive = true;
      unawaited(AndroidPlatform.setKeepScreenOn(true));
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    }
  }

  void _releaseKeepScreenAndUi({bool keepStandbyOverlay = false}) {
    if (_keepScreenActive) {
      _keepScreenActive = false;
      unawaited(AndroidPlatform.setKeepScreenOn(false));
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    if (!keepStandbyOverlay && _standby.value && mounted) {
      _standby.value = false;
    }
  }

  @override
  void deactivate() {
    _releaseKeepScreenAndUi(keepStandbyOverlay: true);
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _standby.removeListener(_onStandbyChanged);
    widget.runtime.removeListener(_onRuntimeChanged);
    _clockTimer?.cancel();
    _burnInTimer?.cancel();
    _releaseKeepScreenAndUi(keepStandbyOverlay: true);
    _scrubPosition.dispose();
    if (widget.standbyModeListenable == null) _standby.dispose();
    if (widget.manuscriptVisibleListenable == null) _showManuscript.dispose();
    super.dispose();
  }

  String _episodeSubtitle(Track? track) {
    if (track == null) return '未在播放';
    final queue = widget.runtime.player.queue;
    final cursor = widget.runtime.player.cursor;
    final album = track.album.isNotEmpty
        ? track.album
        : (widget.creatorAlbum?.title ?? '');
    final posLabel = (queue.isNotEmpty && cursor >= 0 && cursor < queue.length)
        ? '第 ${cursor + 1} / ${queue.length} 集'
        : '';
    return [album, posLabel].where((s) => s.isNotEmpty).join(' · ');
  }

  void _toggleDiscStyle() {
    HapticFeedback.selectionClick();
    setState(() {
      _discStyle = _discStyle == VinylDiscStyle.tintedCover
          ? VinylDiscStyle.classicBlack
          : VinylDiscStyle.tintedCover;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final player = widget.runtime.player;
    final track = widget.track;
    final standby = _standby.value;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final effectiveDuration =
        (player.duration > 0 ? player.duration : track?.duration ?? 0.0)
            .clamp(0.0, double.infinity)
            .toDouble();

    final titleText = track == null
        ? 'XMAir'
        : (track.title.isNotEmpty ? track.title : '声音 ${track.number}');
    final subtitleText = _episodeSubtitle(track);

    Widget buildHeaderInfo({bool center = false, bool dense = false}) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(
            titleText,
            maxLines: dense ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            textAlign: center ? TextAlign.center : TextAlign.start,
            style: (dense
                    ? theme.textTheme.titleMedium
                    : theme.textTheme.titleLarge)
                ?.copyWith(
              fontWeight: FontWeight.w700,
              height: dense ? 1.18 : 1.24,
            ),
          ),
          if (subtitleText.isNotEmpty) ...[
            SizedBox(height: dense ? 2 : 4),
            GestureDetector(
              onTap: track != null && track.albumId.isNotEmpty
                  ? () => widget.onOpenAlbum(track.albumId)
                  : null,
              child: Text(
                subtitleText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: center ? TextAlign.center : TextAlign.start,
                style: (dense
                        ? theme.textTheme.bodySmall
                        : theme.textTheme.bodyMedium)
                    ?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
          if (widget.errorText != null) ...[
            SizedBox(height: dense ? 2 : 4),
            Text(
              widget.errorText!,
              maxLines: dense ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              textAlign: center ? TextAlign.center : TextAlign.start,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            ),
          ],
        ],
      );
    }

    Widget buildStage({
      required double maxWidth,
      required double maxHeight,
      required VinylStageMode stageMode,
      required VoidCallback onTapPrimary,
      double? scrubPos,
      bool isStandby = false,
    }) {
      return VinylTurntableWidget(
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        stageMode: stageMode,
        discStyle: _discStyle,
        coverUrl: track?.coverUrl?.toString(),
        playing: player.playing,
        buffering: player.buffering,
        playbackRate: player.rate,
        duration: effectiveDuration,
        positionListenable: player.positionListenable,
        playbackEpoch: player.playbackEpoch,
        formatTime: widget.formatTime,
        onTapCenterOrDisc: onTapPrimary,
        onTapSleeve: onTapPrimary,
        onTapTonearm: (track == null && !player.loading)
            ? null
            : widget.onPlayPause,
        onSeekCommit: (target, epoch) =>
            widget.onSeekCommit(target, expectedEpoch: epoch),
        scrubPosition: scrubPos,
        onScrubChanged: (v) => _scrubPosition.value = v,
        standbyMode: isStandby,
      );
    }

    Widget buildManuscriptPanel({VoidCallback? onClose}) {
      return VinylManuscriptOverlay(
        runtime: widget.runtime,
        track: track,
        creatorAlbum: widget.creatorAlbum,
        manuscript: widget.manuscript,
        manuscriptLoading: widget.manuscriptLoading,
        manuscriptError: widget.manuscriptError,
        onRetryManuscript: widget.onRetryManuscript,
        onAddBookmark: widget.onAddBookmark,
        onJumpToPosition: (pos) => widget.onSeekCommit(pos),
        formatTime: widget.formatTime,
        visible: true,
        onClose: onClose,
      );
    }

    // Standby Mode across all 4 layouts
    if (standby) {
      final offset = disableAnim
          ? Offset.zero
          : _burnInOffsets[_burnInStep];
      final clockStr =
          '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}';

      return VinylAmbientBackdrop(
        standbyMode: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _standby.value = false,
            child: SafeArea(
              minimum: const EdgeInsets.all(14),
              child: Transform.translate(
                offset: offset,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final horizontal = constraints.maxWidth > constraints.maxHeight;
                    final tablet =
                        math.min(constraints.maxWidth, constraints.maxHeight) >=
                        500;
                    final clockFontSize = tablet
                        ? (horizontal ? 78.0 : 68.0)
                        : (horizontal ? 52.0 : 56.0);

                    final clockInfo = Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: horizontal
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Text(
                          clockStr,
                          style: theme.textTheme.displayLarge?.copyWith(
                            fontSize: clockFontSize,
                            fontWeight: FontWeight.w200,
                            letterSpacing: 2.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: colors.onSurface.withValues(alpha: 0.90),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          titleText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: horizontal ? TextAlign.start : TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface.withValues(alpha: 0.84),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: horizontal ? 260 : 220,
                          child: ValueListenableBuilder<double>(
                            valueListenable: player.positionListenable,
                            builder: (context, pos, _) {
                              final ratio = effectiveDuration > 0
                                  ? (pos / effectiveDuration).clamp(0.0, 1.0)
                                  : 0.0;
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 2.5,
                                  backgroundColor: colors.onSurface.withValues(
                                    alpha: 0.12,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '轻触任意处退出摆件模式',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant.withValues(
                              alpha: 0.60,
                            ),
                          ),
                        ),
                      ],
                    );

                    if (horizontal) {
                      final stageMaxW = constraints.maxWidth * 0.54;
                      final stageMaxH = constraints.maxHeight * 0.84;
                      return Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            buildStage(
                              maxWidth: stageMaxW,
                              maxHeight: stageMaxH,
                              stageMode: tablet
                                  ? VinylStageMode.horizontalWide
                                  : VinylStageMode.compactLandscape,
                              onTapPrimary: () => _standby.value = false,
                              isStandby: true,
                            ),
                            SizedBox(width: tablet ? 44 : 24),
                            Flexible(child: clockInfo),
                          ],
                        ),
                      );
                    }

                    final stageMaxW = math.min(constraints.maxWidth * 0.90, 560.0);
                    final stageMaxH = constraints.maxHeight * 0.44;
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          buildStage(
                            maxWidth: stageMaxW,
                            maxHeight: stageMaxH,
                            stageMode: VinylStageMode.portraitBalanced,
                            onTapPrimary: () => _standby.value = false,
                            isStandby: true,
                          ),
                          const SizedBox(height: 26),
                          clockInfo,
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    }

    final headerActions = [
      IconButton(
        tooltip: _discStyle == VinylDiscStyle.tintedCover
            ? '切换经典黑胶盘面'
            : '切换封面彩胶盘面',
        onPressed: _toggleDiscStyle,
        icon: Icon(
          _discStyle == VinylDiscStyle.tintedCover
              ? Icons.album_outlined
              : Icons.palette_outlined,
        ),
      ),
      IconButton(
        key: const ValueKey('toggleStandardPlayer'),
        tooltip: '切回常规播放页',
        onPressed: widget.onSwitchStandard,
        icon: const Icon(Icons.view_agenda_outlined),
      ),
      IconButton(
        tooltip: '播放设置',
        onPressed: widget.onOpenSettings,
        icon: const Icon(Icons.settings_outlined),
      ),
    ];

    final header = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 240) {
          widget.onDismiss();
        }
      },
      child: AppHeader(
        leading: IconButton(
          tooltip: '收起播放器',
          onPressed: widget.onDismiss,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
        ),
        title: Text(
          '黑胶沉浸',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        actions: headerActions,
      ),
    );

    return VinylAmbientBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: LiquidGlassGroup(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, outerConstraints) {
                final fullW = outerConstraints.maxWidth;
                final fullH = outerConstraints.maxHeight;
                final phoneLandscape = fullW > fullH && fullH < 520;

                return Column(
                  children: [
                    if (!phoneLandscape)
                      header
                    else
                      // Compact single-line toolbar for phone landscape to preserve vertical stage height
                      SizedBox(
                        height: 40,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: '收起播放器',
                                onPressed: widget.onDismiss,
                                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                              ),
                              Text(
                                '黑胶沉浸',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              ...headerActions,
                            ],
                          ),
                        ),
                      ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final h = constraints.maxHeight;
                          final tabletLandscape = w >= 700 && h >= 500 && w > h;
                          final tabletPortrait = w >= 600 && h >= w;
                          final shortLandscape = w > h && !tabletLandscape;

                          return ValueListenableBuilder<double?>(
                            valueListenable: _scrubPosition,
                            builder: (context, scrubPos, _) {
                              VinylControlIsland buildControlIsland({
                                required bool disableGlass,
                                bool compact = false,
                                bool ultraCompactLandscape = false,
                                bool showMs = false,
                              }) {
                                return VinylControlIsland(
                                  runtime: widget.runtime,
                                  track: track,
                                  busy: widget.busy,
                                  cancelling: widget.cancelling,
                                  formatTime: widget.formatTime,
                                  onPlayPause: widget.onPlayPause,
                                  onPrevious: track == null
                                      ? null
                                      : () => widget.onAct(player.previous),
                                  onNext: track == null
                                      ? null
                                      : () => widget.onAct(player.next),
                                  onSeekBackward: track == null
                                      ? null
                                      : () => widget.onAct(player.seekBackward),
                                  onSeekForward: track == null
                                      ? null
                                      : () => widget.onAct(player.seekForward),
                                  onSeekCommit: (target) =>
                                      widget.onSeekCommit(target),
                                  onOpenQueue: () {
                                    if (tabletLandscape) {
                                      setState(() => _tabletRightTab = 1);
                                    } else {
                                      widget.onOpenQueueSheet();
                                    }
                                  },
                                  onToggleManuscript: () {
                                    if (tabletLandscape) {
                                      setState(() => _tabletRightTab = 0);
                                    } else {
                                      _showManuscript.value =
                                          !_showManuscript.value;
                                    }
                                  },
                                  onToggleStandby: () => _standby.value = true,
                                  showingManuscript: tabletLandscape
                                      ? _tabletRightTab == 0
                                      : showMs,
                                  disableLiquidGlass: disableGlass,
                                  scrubPosition: scrubPos,
                                  onScrubChanged: (v) =>
                                      _scrubPosition.value = v,
                                  compact: compact,
                                  ultraCompactLandscape: ultraCompactLandscape,
                                );
                              }

                              // 1. Tablet Landscape (Flagship dual-pane studio)
                              if (tabletLandscape) {
                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    24,
                                    8,
                                    24,
                                    16,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 54,
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.translucent,
                                          onVerticalDragEnd: (d) {
                                            if ((d.primaryVelocity ?? 0) > 240) {
                                              widget.onDismiss();
                                            }
                                          },
                                          child: LayoutBuilder(
                                            builder: (context, leftBox) {
                                              final infoReserve = 82.0;
                                              return Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.spaceEvenly,
                                                children: [
                                                  buildStage(
                                                    maxWidth: leftBox.maxWidth,
                                                    maxHeight: math.max(
                                                      180.0,
                                                      leftBox.maxHeight -
                                                          infoReserve -
                                                          16,
                                                    ),
                                                    stageMode: VinylStageMode
                                                        .horizontalWide,
                                                    onTapPrimary: () => setState(
                                                      () => _tabletRightTab = 0,
                                                    ),
                                                    scrubPos: scrubPos,
                                                  ),
                                                  ConstrainedBox(
                                                    constraints:
                                                        const BoxConstraints(
                                                      maxWidth: 460,
                                                    ),
                                                    child: buildHeaderInfo(
                                                      center: true,
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 24),
                                      Expanded(
                                        flex: 46,
                                        child: Column(
                                          children: [
                                            Row(
                                              children: [
                                                ChoiceChip(
                                                  label: const Text('文稿与书签'),
                                                  selected:
                                                      _tabletRightTab == 0,
                                                  onSelected: (_) => setState(
                                                    () => _tabletRightTab = 0,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                ChoiceChip(
                                                  label: const Text('选集队列'),
                                                  selected:
                                                      _tabletRightTab == 1,
                                                  onSelected: (_) => setState(
                                                    () => _tabletRightTab = 1,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            Expanded(
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: colors
                                                      .surfaceContainerLow
                                                      .withValues(
                                                        alpha: dark ? 0.62 : 0.72,
                                                      ),
                                                  borderRadius:
                                                      BorderRadius.circular(24),
                                                  border: Border.all(
                                                    color: colors.outlineVariant
                                                        .withValues(alpha: 0.25),
                                                    width: 0.8,
                                                  ),
                                                ),
                                                clipBehavior: Clip.antiAlias,
                                                child: _tabletRightTab == 0
                                                    ? buildManuscriptPanel()
                                                    : PlayerQueuePanel(
                                                        key: ValueKey(
                                                          widget.runtime.player,
                                                        ),
                                                        runtime: widget.runtime,
                                                      ),
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            buildControlIsland(
                                              disableGlass: false,
                                              compact: h < 620,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }

                              // 2. Phone / Compact Landscape (Zero-scroll one-screen dual layout)
                              if (shortLandscape) {
                                return ValueListenableBuilder<bool>(
                                  valueListenable: _showManuscript,
                                  builder: (context, showMs, _) {
                                    return Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        14,
                                        2,
                                        14,
                                        8,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            flex: 46,
                                            child: Center(
                                              child: LayoutBuilder(
                                                builder: (context, stageBox) {
                                                  return buildStage(
                                                    maxWidth: stageBox.maxWidth,
                                                    maxHeight:
                                                        stageBox.maxHeight,
                                                    stageMode: VinylStageMode
                                                        .compactLandscape,
                                                    onTapPrimary: () =>
                                                        _showManuscript.value =
                                                            !_showManuscript
                                                                .value,
                                                    scrubPos: scrubPos,
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            flex: 54,
                                            child: showMs
                                                ? buildManuscriptPanel(
                                                    onClose: () =>
                                                        _showManuscript.value =
                                                            false,
                                                  )
                                                : Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.center,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .stretch,
                                                    children: [
                                                      buildHeaderInfo(
                                                        center: false,
                                                        dense: true,
                                                      ),
                                                      const SizedBox(height: 6),
                                                      Flexible(
                                                        child: FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          alignment:
                                                              Alignment.center,
                                                          child: SizedBox(
                                                            width: w * 0.51,
                                                            child:
                                                                buildControlIsland(
                                                              disableGlass: true,
                                                              ultraCompactLandscape:
                                                                  true,
                                                              showMs: showMs,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              }

                              // 3. Tablet Portrait (Editorial wide-stage portrait)
                              if (tabletPortrait) {
                                final contentW = math.min(w - 48, 560.0);
                                final stageMaxW = math.min(w - 40, 620.0);
                                return ValueListenableBuilder<bool>(
                                  valueListenable: _showManuscript,
                                  builder: (context, showMs, _) {
                                    return Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        24,
                                        8,
                                        24,
                                        20,
                                      ),
                                      child: Column(
                                        children: [
                                          Expanded(
                                            child: LayoutBuilder(
                                              builder: (context, stageBox) {
                                                return Stack(
                                                  alignment: Alignment.center,
                                                  children: [
                                                    AnimatedOpacity(
                                                      opacity: showMs ? 0.08 : 1.0,
                                                      duration: disableAnim
                                                          ? Duration.zero
                                                          : const Duration(
                                                              milliseconds: 240,
                                                            ),
                                                      child: IgnorePointer(
                                                        ignoring: showMs,
                                                        child: Center(
                                                          child: buildStage(
                                                            maxWidth: stageMaxW,
                                                            maxHeight: stageBox
                                                                .maxHeight,
                                                            stageMode:
                                                                VinylStageMode
                                                                    .portraitBalanced,
                                                            onTapPrimary: () =>
                                                                _showManuscript
                                                                        .value =
                                                                    true,
                                                            scrubPos: scrubPos,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    if (showMs)
                                                      Positioned.fill(
                                                        child: Center(
                                                          child: ConstrainedBox(
                                                            constraints:
                                                                BoxConstraints(
                                                              maxWidth: contentW,
                                                            ),
                                                            child:
                                                                buildManuscriptPanel(
                                                              onClose: () =>
                                                                  _showManuscript
                                                                          .value =
                                                                      false,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          SizedBox(
                                            width: contentW,
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                buildHeaderInfo(center: false),
                                                const SizedBox(height: 14),
                                                buildControlIsland(
                                                  disableGlass: false,
                                                  showMs: showMs,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              }

                              // 4. Phone Portrait
                              return ValueListenableBuilder<bool>(
                                valueListenable: _showManuscript,
                                builder: (context, showMs, _) {
                                  return Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      12,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: LayoutBuilder(
                                            builder: (context, stageBox) {
                                              return Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  GestureDetector(
                                                    behavior: HitTestBehavior
                                                        .translucent,
                                                    onVerticalDragEnd: (d) {
                                                      if ((d.primaryVelocity ??
                                                              0) >
                                                          240) {
                                                        widget.onDismiss();
                                                      }
                                                    },
                                                    child: AnimatedOpacity(
                                                      opacity: showMs
                                                          ? 0.08
                                                          : 1.0,
                                                      duration: disableAnim
                                                          ? Duration.zero
                                                          : const Duration(
                                                              milliseconds: 240,
                                                            ),
                                                      child: IgnorePointer(
                                                        ignoring: showMs,
                                                        child: Center(
                                                          child: buildStage(
                                                            maxWidth: stageBox
                                                                .maxWidth,
                                                            maxHeight: stageBox
                                                                .maxHeight,
                                                            stageMode:
                                                                VinylStageMode
                                                                    .portraitBalanced,
                                                            onTapPrimary: () =>
                                                                _showManuscript
                                                                        .value =
                                                                    true,
                                                            scrubPos: scrubPos,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  if (showMs)
                                                    Positioned.fill(
                                                      child:
                                                          buildManuscriptPanel(
                                                        onClose: () =>
                                                            _showManuscript
                                                                .value = false,
                                                      ),
                                                    ),
                                                ],
                                              );
                                            },
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: buildHeaderInfo(center: false),
                                        ),
                                        const SizedBox(height: 10),
                                        buildControlIsland(
                                          disableGlass: h < 580,
                                          compact: h < 640,
                                          showMs: showMs,
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

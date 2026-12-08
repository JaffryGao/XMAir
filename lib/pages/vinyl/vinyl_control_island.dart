import 'package:flutter/material.dart';

import '../../common/widgets/liquid_glass_surface.dart';
import '../../common/widgets/magnetic_ruler_progress.dart';
import '../../common/widgets/prism_liquid_glass.dart';
import '../../models/xmly_models.dart';
import '../../services/app_runtime.dart';
import '../../services/playback_policy.dart';
import '../playback_settings_page.dart';
import '../playback_skip_control.dart';

/// Restrained, breathable audiobook control dock for Vinyl Immersive mode:
/// - Single-row balanced transport + magnetic ruler progress synced with platter scrubbing
/// - Single compact utility bar (speed, sleep timer, queue, manuscript, standby)
/// - Ultra-compact landscape mode fits mobile landscape without scrolling
class VinylControlIsland extends StatelessWidget {
  const VinylControlIsland({
    required this.runtime,
    required this.track,
    required this.busy,
    required this.cancelling,
    required this.formatTime,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    required this.onSeekBackward,
    required this.onSeekForward,
    required this.onSeekCommit,
    required this.onOpenQueue,
    required this.onToggleManuscript,
    required this.onToggleStandby,
    required this.showingManuscript,
    required this.disableLiquidGlass,
    this.scrubPosition,
    this.onScrubChanged,
    this.compact = false,
    this.ultraCompactLandscape = false,
    super.key,
  });

  final AppRuntime runtime;
  final Track? track;
  final bool busy;
  final bool cancelling;
  final String Function(double seconds) formatTime;
  final VoidCallback onPlayPause;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onSeekBackward;
  final VoidCallback? onSeekForward;
  final ValueChanged<double> onSeekCommit;
  final VoidCallback onOpenQueue;
  final VoidCallback onToggleManuscript;
  final VoidCallback onToggleStandby;
  final bool showingManuscript;
  final bool disableLiquidGlass;
  final double? scrubPosition;
  final ValueChanged<double?>? onScrubChanged;
  final bool compact;
  final bool ultraCompactLandscape;

  String _speedLabel(double rate) {
    final text = rate.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return '$text×';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final player = runtime.player;
    final settings = player.effectiveSettings;
    final sleep = player.policy.sleepRequest;
    final remaining = player.policy.remainingDuration;
    final max = (player.duration > 0 ? player.duration : track?.duration ?? 0.0)
        .clamp(0.0, double.infinity)
        .toDouble();

    final sleepLabel = sleep == null
        ? '定时'
        : sleep.mode == SleepMode.endOfTrack
        ? '播完'
        : remaining != null
        ? '${remaining.inMinutes + (remaining.inSeconds % 60 > 0 ? 1 : 0)}分'
        : '${sleep.minutes}分';

    final speedLabel = _speedLabel(settings.speed);
    final isDense = compact || ultraCompactLandscape;

    Widget actionTile({
      required IconData icon,
      required String label,
      required VoidCallback? onTap,
      bool active = false,
    }) {
      final fg = active
          ? colors.primary
          : colors.onSurface.withValues(alpha: dark ? 0.80 : 0.72);
      return Expanded(
        child: Material(
          color: active
              ? colors.primary.withValues(alpha: dark ? 0.16 : 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: ultraCompactLandscape ? 4 : 6,
                horizontal: 2,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: ultraCompactLandscape ? 16 : 18,
                    color: fg,
                  ),
                  SizedBox(height: ultraCompactLandscape ? 1 : 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: ultraCompactLandscape ? 10 : 10.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final playSize = ultraCompactLandscape ? 46.0 : (compact ? 52.0 : 58.0);
    final transportGap = ultraCompactLandscape ? 2.0 : (compact ? 4.0 : 8.0);

    final islandBody = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!ultraCompactLandscape &&
            (settings.skipIntroSeconds > 0 || settings.skipOutroSeconds > 0))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => showSkipSegmentsSettings(context, runtime),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Text(
                  '已设跳过片头 ${settings.skipIntroSeconds}s / 片尾 ${settings.skipOutroSeconds}s',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ),
          ),
        RepaintBoundary(
          child: ValueListenableBuilder<double>(
            valueListenable: player.positionListenable,
            builder: (context, rawPosition, _) {
              final resolved = max > 0
                  ? rawPosition.clamp(0.0, max).toDouble()
                  : 0.0;
              return MagneticRulerProgress(
                position: resolved,
                previewPosition: scrubPosition,
                onPreviewChanged: onScrubChanged,
                enabled: track != null && !busy && max > 0,
                duration: max,
                formatTime: formatTime,
                onSeek: onSeekCommit,
              );
            },
          ),
        ),
        SizedBox(height: transportGap),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _SkipStepButton(
              icon: Icons.replay_rounded,
              seconds: settings.seekBackwardSeconds,
              tooltip: '后退 ${settings.seekBackwardSeconds} 秒',
              compact: ultraCompactLandscape,
              onPressed: track == null ? null : onSeekBackward,
            ),
            IconButton(
              tooltip: '上一集',
              onPressed: track == null ? null : onPrevious,
              visualDensity: ultraCompactLandscape
                  ? VisualDensity.compact
                  : VisualDensity.standard,
              iconSize: ultraCompactLandscape ? 24 : 28,
              icon: const Icon(Icons.skip_previous_rounded),
            ),
            SizedBox(
              width: playSize,
              height: playSize,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                ),
                onPressed: (track == null && !player.loading)
                    ? null
                    : onPlayPause,
                child: player.loading || cancelling
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: colors.onPrimary,
                        ),
                      )
                    : Icon(
                        player.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: ultraCompactLandscape ? 26 : (compact ? 28 : 32),
                      ),
              ),
            ),
            IconButton(
              tooltip: '下一集',
              onPressed: track == null ? null : onNext,
              visualDensity: ultraCompactLandscape
                  ? VisualDensity.compact
                  : VisualDensity.standard,
              iconSize: ultraCompactLandscape ? 24 : 28,
              icon: const Icon(Icons.skip_next_rounded),
            ),
            _SkipStepButton(
              icon: Icons.forward_rounded,
              seconds: settings.seekForwardSeconds,
              tooltip: '前进 ${settings.seekForwardSeconds} 秒',
              compact: ultraCompactLandscape,
              onPressed: track == null ? null : onSeekForward,
            ),
          ],
        ),
        SizedBox(height: ultraCompactLandscape ? 4 : (isDense ? 6 : 8)),
        Row(
          children: [
            actionTile(
              icon: Icons.speed_rounded,
              label: speedLabel,
              active: (settings.speed - 1.0).abs() > 0.01,
              onTap: () => showQuickPlaybackSettings(
                context,
                runtime,
                albumId: track?.albumId.isNotEmpty == true
                    ? track!.albumId
                    : null,
                albumTitle: track?.album,
              ),
            ),
            actionTile(
              icon: sleep == null ? Icons.timer_outlined : Icons.timer,
              label: sleepLabel,
              active: sleep != null,
              onTap: () => showSleepTimerDialog(context, runtime),
            ),
            actionTile(
              icon: Icons.queue_music_rounded,
              label: '选集',
              onTap: onOpenQueue,
            ),
            actionTile(
              icon: showingManuscript
                  ? Icons.album_rounded
                  : Icons.article_outlined,
              label: showingManuscript ? '唱盘' : '文稿',
              active: showingManuscript,
              onTap: onToggleManuscript,
            ),
            actionTile(
              icon: Icons.nightlight_round,
              label: '摆件',
              onTap: onToggleStandby,
            ),
          ],
        ),
      ],
    );

    final surface = LiquidGlassSurface(
      tone: GlassTone.elevated,
      sigma: 16,
      enableBlur: !disableLiquidGlass,
      edge: GlassEdge.top,
      borderRadius: BorderRadius.circular(ultraCompactLandscape ? 22 : 26),
      padding: EdgeInsets.fromLTRB(
        ultraCompactLandscape ? 10 : 12,
        ultraCompactLandscape ? 6 : (compact ? 8 : 10),
        ultraCompactLandscape ? 10 : 12,
        ultraCompactLandscape ? 6 : (compact ? 8 : 10),
      ),
      child: islandBody,
    );

    return disableLiquidGlass
        ? LiquidGlassScope(enabled: false, child: surface)
        : surface;
  }
}

class _SkipStepButton extends StatelessWidget {
  const _SkipStepButton({
    required this.icon,
    required this.seconds,
    required this.tooltip,
    required this.onPressed,
    this.compact = false,
  });

  final IconData icon;
  final int seconds;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onPressed,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 8,
            vertical: compact ? 3 : 5,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: compact ? 19 : 21,
                color: onPressed == null
                    ? theme.disabledColor
                    : theme.colorScheme.onSurface,
              ),
              Text(
                '${seconds}s',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: compact ? 9.5 : 10,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: onPressed == null
                      ? theme.disabledColor
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

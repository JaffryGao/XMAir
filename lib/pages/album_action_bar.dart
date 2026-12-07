import 'package:flutter/material.dart';

import '../common/widgets/liquid_glass_surface.dart';
import '../services/app_log.dart';

/// The same account-owned actions remain visible on album detail surfaces.
class AlbumActionBar extends StatelessWidget {
  const AlbumActionBar({
    required this.subscribed,
    required this.subscriptionBusy,
    required this.onSubscribe,
    required this.playLabel,
    required this.onPlay,
    this.subscriptionError,
    this.playBusy = false,
    super.key,
  });

  final bool? subscribed;
  final bool subscriptionBusy, playBusy;
  final String? subscriptionError;
  final String playLabel;
  final VoidCallback? onSubscribe, onPlay;

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      "lib/pages/album_action_bar.dart::AlbumActionBar.build",
    );
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: LiquidGlassSurface(
            tone: GlassTone.chrome,
            sigma: 22,
            edge: GlassEdge.none,
            borderRadius: BorderRadius.circular(32),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (subscriptionError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      subscriptionError!,
                      style: TextStyle(color: colors.error),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                Row(
                  children: [
                    Flexible(
                      flex: 2,
                      child: TextButton(
                        onPressed: subscriptionBusy ? null : onSubscribe,
                        style: TextButton.styleFrom(
                          backgroundColor: colors.surface.withValues(
                            alpha: dark ? 0.28 : 0.56,
                          ),
                          foregroundColor: subscribed == true
                              ? colors.onSurfaceVariant
                              : colors.primary,
                          minimumSize: const Size(96, 46),
                          shape: const StadiumBorder(),
                        ),
                        child: subscriptionBusy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                subscribed == true
                                    ? '✓ 已订阅'
                                    : subscribed == false
                                    ? '+ 订阅'
                                    : '订阅',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: FilledButton.icon(
                        onPressed: playBusy ? null : onPlay,
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.primary,
                          foregroundColor: colors.onPrimary,
                          minimumSize: const Size(0, 46),
                          shape: const StadiumBorder(),
                        ),
                        icon: playBusy
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.onPrimary,
                                ),
                              )
                            : const Icon(
                                Icons.play_circle_fill_rounded,
                                size: 20,
                              ),
                        label: Text(
                          playLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

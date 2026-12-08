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
                      child: OutlinedButton.icon(
                        onPressed: subscriptionBusy ? null : onSubscribe,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: colors.surface.withValues(
                            alpha: dark ? 0.34 : 0.72,
                          ),
                          foregroundColor: subscribed == true
                              ? colors.onSurfaceVariant
                              : colors.primary,
                          side: BorderSide(
                            color: subscribed == true
                                ? colors.outlineVariant.withValues(alpha: 0.4)
                                : colors.primary.withValues(alpha: 0.35),
                            width: 1,
                          ),
                          minimumSize: const Size(96, 46),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: const StadiumBorder(),
                        ),
                        icon: subscriptionBusy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                subscribed == true
                                    ? Icons.bookmark_added_rounded
                                    : Icons.bookmark_add_outlined,
                                size: 18,
                              ),
                        label: Text(
                          subscribed == true ? '已订阅' : '订阅',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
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
                                Icons.play_arrow_rounded,
                                size: 22,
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

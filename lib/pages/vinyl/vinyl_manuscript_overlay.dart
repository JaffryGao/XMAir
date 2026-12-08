import 'package:flutter/material.dart';

import '../../models/xmly_models.dart';
import '../../services/app_runtime.dart';
import '../manuscript_reader.dart';

/// Translucent floating manuscript & bookmark overlay shown when tapping the vinyl disc
/// or inside the right pane on tablets.
/// - Plain text uses a native ShaderMask vertical fade scroll stream.
/// - HTML manuscripts stay alive per track via Visibility + IgnorePointer inside
///   a high-opacity surface card to prevent WebView2 flicker/PlatformView bleed.
/// - Tracks without manuscripts fall back cleanly to track/album intro + track bookmarks.
class VinylManuscriptOverlay extends StatelessWidget {
  const VinylManuscriptOverlay({
    required this.runtime,
    required this.track,
    required this.creatorAlbum,
    required this.manuscript,
    required this.manuscriptLoading,
    required this.manuscriptError,
    required this.onRetryManuscript,
    required this.onAddBookmark,
    required this.onJumpToPosition,
    required this.formatTime,
    required this.visible,
    this.onClose,
    super.key,
  });

  final AppRuntime runtime;
  final Track? track;
  final Album? creatorAlbum;
  final String? manuscript;
  final bool manuscriptLoading;
  final String? manuscriptError;
  final VoidCallback onRetryManuscript;
  final VoidCallback onAddBookmark;
  final ValueChanged<double> onJumpToPosition;
  final String Function(double seconds) formatTime;
  final bool visible;
  final VoidCallback? onClose;

  bool get _isHtml {
    final text = manuscript;
    return text != null && (text.contains('<') || text.contains('&'));
  }

  List<Map<String, dynamic>> _bookmarksForTrack(Track current) {
    final libMap = runtime.storage.state['library'];
    if (libMap is! Map) return const [];
    final lib = libMap[runtime.player.libraryIdentity];
    if (lib is! Map) return const [];
    final rawList = lib['bookmarks'];
    if (rawList is! List) return const [];
    final items = <Map<String, dynamic>>[];
    for (final entry in rawList) {
      if (entry is! Map) continue;
      final t = entry['track'];
      if (t is Map && t['id'] == current.id) {
        items.add(Map<String, dynamic>.from(entry));
      }
    }
    return items.reversed.toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final current = track;

    if (current == null) {
      return const Center(child: Text('尚未选择声音'));
    }

    final text = manuscript?.trim();
    final hasManuscript = text != null && text.isNotEmpty;
    final isHtml = hasManuscript && _isHtml;
    final bookmarks = _bookmarksForTrack(current);
    final intro = current.intro.trim().isNotEmpty
        ? current.intro.trim()
        : (creatorAlbum?.intro.trim() ?? '');

    Widget body;
    if (manuscriptLoading && !hasManuscript) {
      body = const Center(child: CircularProgressIndicator());
    } else if (manuscriptError != null && !hasManuscript) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(manuscriptError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: onRetryManuscript,
                child: const Text('重试加载文稿'),
              ),
            ],
          ),
        ),
      );
    } else if (isHtml) {
      body = Container(
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.28),
            width: 0.8,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Visibility(
          visible: visible,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: IgnorePointer(
            ignoring: !visible,
            child: ManuscriptReader(
              key: ValueKey('vinyl-ms-${current.id}'),
              manuscript: text,
              showTitle: false,
            ),
          ),
        ),
      );
    } else if (hasManuscript) {
      body = ShaderMask(
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x00FFFFFF),
            Color(0xFFFFFFFF),
            Color(0xFFFFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: [0.0, 0.08, 0.90, 1.0],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
          child: SelectableText(
            text,
            style: theme.textTheme.bodyLarge?.copyWith(
              height: 1.78,
              letterSpacing: 0.2,
              color: colors.onSurface.withValues(alpha: dark ? 0.92 : 0.88),
            ),
          ),
        ),
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          if (intro.isNotEmpty) ...[
            Text(
              '内容简介',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              intro,
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.65,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
          ],
          Row(
            children: [
              Text(
                '本集书签 (${bookmarks.length})',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: onAddBookmark,
                icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                label: const Text('打书签'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (bookmarks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                intro.isEmpty
                    ? '本集暂无文稿与书签，可点击右上角随时记录关键时刻'
                    : '暂无本集书签，点击上方按钮记录当前进度',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            )
          else
            for (final item in bookmarks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: colors.surfaceContainerHighest.withValues(
                    alpha: dark ? 0.42 : 0.65,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Icon(
                      Icons.bookmark_rounded,
                      size: 18,
                      color: colors.primary,
                    ),
                    title: Text(
                      formatTime(
                        (item['position'] is num)
                            ? (item['position'] as num).toDouble()
                            : 0.0,
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    subtitle: (item['note'] is String &&
                            (item['note'] as String).isNotEmpty)
                        ? Text(
                            item['note'] as String,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          )
                        : null,
                    trailing: const Icon(Icons.play_arrow_rounded, size: 20),
                    onTap: () {
                      final pos = item['position'] is num
                          ? (item['position'] as num).toDouble()
                          : 0.0;
                      onJumpToPosition(pos);
                    },
                  ),
                ),
              ),
        ],
      );
    }

    return Column(
      children: [
        if (onClose != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(
              children: [
                Text(
                  hasManuscript ? '声音文稿' : '简介与书签',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '添加当前书签',
                  onPressed: onAddBookmark,
                  icon: const Icon(Icons.bookmark_add_outlined, size: 20),
                ),
                IconButton(
                  tooltip: '返回黑胶唱盘',
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),
        Expanded(child: body),
        if (onClose != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: FilledButton.tonalIcon(
              onPressed: onClose,
              icon: const Icon(Icons.album_rounded, size: 18),
              label: const Text('返回唱机'),
            ),
          ),
      ],
    );
  }
}

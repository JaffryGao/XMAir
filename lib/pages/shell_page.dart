// Material navigation adapted from PiliPlus lib/pages/main/view.dart
// (NavigationBar and NavigationRail branches), commit
// d9e9626f1a3f89cd9ca85e18f61aaba02634e12a (GNU GPL v3).
// Source: https://github.com/bggRGjQaUbCoE/PiliPlus
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../common/theme.dart';
import '../common/widgets/adaptive_text.dart';
import '../common/widgets/app_header.dart';
import '../common/widgets/liquid_glass_surface.dart';
import '../common/widgets/prism_liquid_glass.dart';
import '../services/app_runtime.dart';
import '../services/app_log.dart';
import '../services/account_service.dart';
import '../services/download_service.dart' show DownloadStopped;
import '../storage/app_storage.dart';
import '../services/update_service.dart';
import 'settings_page.dart';
import 'home_page.dart';
import 'listening_page.dart';
import '../models/xmly_models.dart';
import 'download_page.dart';
import 'player_panel.dart';

class ShellPage extends StatefulWidget {
  const ShellPage({
    required this.appearance,
    required this.runtime,
    this.miniPlayerKey,
    this.onExpandPlayer,
    this.onMiniPlayer,
    this.onTray,
    super.key,
  });

  final AppAppearance appearance;
  final AppRuntime runtime;
  final GlobalKey? miniPlayerKey;
  final VoidCallback? onExpandPlayer;
  final VoidCallback? onMiniPlayer;
  final VoidCallback? onTray;

  @override
  State<ShellPage> createState() {
    AppLog.instance.trace("lib/pages/shell_page.dart::ShellPage.createState");
    return _ShellPageState();
  }
}

class _ShellPageState extends State<ShellPage> {
  int _selectedIndex = 0;
  bool _preparingDownload = false;
  late final UpdateService _updates;

  @override
  void initState() {
    AppLog.instance.trace(
      "lib/pages/shell_page.dart::_ShellPageState.initState",
    );

    super.initState();
    _updates = UpdateService(widget.runtime.storage);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppLog.instance.trace(
        "lib/pages/shell_page.dart::_ShellPageState.initState.closure#1",
      );

      if (mounted) unawaited(_updates.check(context));
    });
  }

  @override
  void dispose() {
    AppLog.instance.trace("lib/pages/shell_page.dart::_ShellPageState.dispose");

    _updates.dispose();
    super.dispose();
  }

  Future<void> _download(List<Track> tracks) {
    AppLog.instance.trace(
      "lib/pages/shell_page.dart::_ShellPageState._download",
    );
    return AppLog.instance.runWithErrorScope(() async {
      AppLog.instance.trace(
        "lib/pages/shell_page.dart::_ShellPageState._download.closure#1",
      );

      if (_preparingDownload) return;
      _preparingDownload = true;
      try {
        await requestDownloads(context, widget.runtime, tracks);
      } catch (error, stack) {
        final expected =
            error is DownloadStopped ||
            error is FormatException ||
            (error is AccountException &&
                const {
                  'credential_missing',
                  'missing',
                  'paused',
                  'closed',
                  'not_loaded',
                  'credential_mismatch',
                  'archive_invalid',
                  'quota_invalid',
                  'unsettled',
                }.contains(error.code)) ||
            (error is StorageException &&
                const {'too_large', 'secret_in_state'}.contains(error.code)) ||
            (error is XmlyException &&
                const {
                  'invalid_credentials',
                  'invalid_id',
                  'invalid_quality',
                  'login_required',
                  'login_expired',
                  'auth_required',
                  'missing_account',
                  'confirmation_required',
                  'confirmation_changed',
                  'insufficient_quota',
                  'usage_uncertain',
                  'original_account_required',
                  'receipt_required',
                  'task_busy',
                  'batch_invalid',
                  'catalogue_limit',
                  'invalid_settings',
                  'invalid_duration',
                  'invalid_space',
                  'invalid_conflict',
                  'media_format',
                  'media_bitrate',
                  'media_settings',
                  'media_tags',
                  'closed',
                  'request_cancelled',
                  'client_closed',
                  'cache_paused',
                  'cache_closed',
                }.contains(error.code));
        if (!expected && !AppLog.instance.errorWasRecorded(error)) {
          AppLog.instance.write(
            AppLogLevel.error,
            'download',
            'Starting selected downloads failed',
            error: error,
            stackTrace: stack,
            promptUser: true,
          );
        }
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                error is XmlyException ? error.message : '下载未开始，请检查账号及下载目录',
              ),
            ),
          );
      } finally {
        _preparingDownload = false;
      }
    });
  }

  static const _destinations = [
    (label: '发现', icon: Icons.home_outlined, selected: Icons.home),
    (label: '听过', icon: Icons.headphones_outlined, selected: Icons.headphones),
    (label: '下载', icon: Icons.download_outlined, selected: Icons.download),
    (label: '设置', icon: Icons.settings_outlined, selected: Icons.settings),
  ];

  void _select(int index) {
    AppLog.instance.trace("lib/pages/shell_page.dart::_ShellPageState._select");
    if (_selectedIndex == index) return;
    setState(() {
      AppLog.instance.trace(
        "lib/pages/shell_page.dart::_ShellPageState._select.closure#1",
      );
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace("lib/pages/shell_page.dart::_ShellPageState.build");

    return LayoutBuilder(
      builder: (context, constraints) {
        AppLog.instance.trace(
          "lib/pages/shell_page.dart::_ShellPageState.build.closure#1",
        );

        final availableWidth =
            constraints.maxWidth - MediaQuery.paddingOf(context).horizontal;
        final platform = Theme.of(context).platform;
        final mobile =
            platform == TargetPlatform.android || platform == TargetPlatform.iOS;
        final useRail = !mobile && availableWidth >= 840;
        final expandedRail = availableWidth >= 1440;
        final compact = availableWidth < (usesWindowHeader ? 600 : 320);
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final railLabelStyle = expandedRail
            ? theme.textTheme.titleMedium
            : theme.textTheme.labelMedium;
        final showFloatingBottomNav = !useRail && !compact;
        final bottomPadding = showFloatingBottomNav
            ? MediaQuery.paddingOf(context).bottom + 92
            : 0.0;

        final mainContent = Column(
          children: [
            ListenableBuilder(
              listenable: widget.runtime,
              builder: (context, _) {
                AppLog.instance.trace(
                  "lib/pages/shell_page.dart::_ShellPageState.build.closure#1.closure#4",
                );
                return widget.runtime.lifecycleError == null
                    ? const SizedBox.shrink()
                    : MaterialBanner(
                        content: Text(widget.runtime.lifecycleError!),
                        actions: [
                          TextButton(
                            onPressed: () {
                              AppLog.instance.trace(
                                "lib/pages/shell_page.dart::_ShellPageState.build.closure#1.closure#4.closure#1",
                              );

                              widget.runtime.lifecycleError = null;
                              widget.runtime.changed();
                            },
                            child: const Text('知道了'),
                          ),
                        ],
                      );
              },
            ),
            Expanded(
              child: MediaQuery(
                data: showFloatingBottomNav
                    ? MediaQuery.of(context).copyWith(
                        padding: MediaQuery.paddingOf(context).copyWith(
                          bottom: bottomPadding,
                        ),
                      )
                    : MediaQuery.of(context),
                child: _ShellPageStack(
                  index: _selectedIndex,
                  children: [
                    HomePage(
                      runtime: widget.runtime,
                      onDownload: _download,
                      onPlayAlbum: widget.runtime.player.playAlbum,
                    ),
                    ListeningPage(
                      runtime: widget.runtime,
                      isActive: _selectedIndex == 1,
                      onDownload: _download,
                      onPlayAlbum: widget.runtime.player.playAlbum,
                    ),
                    DownloadPage(runtime: widget.runtime),
                    SettingsPage(
                      appearance: widget.appearance,
                      runtime: widget.runtime,
                      updates: _updates,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

        return XMAirBackdrop(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            extendBody: showFloatingBottomNav,
            appBar: usesWindowHeader
                ? AppHeader(
                    showBrand: !compact,
                    title: AdaptiveText(_destinations[_selectedIndex].label),
                    actions: [
                      if (widget.onMiniPlayer != null)
                        PopupMenuButton<String>(
                          tooltip: '窗口操作',
                          offset: const Offset(0, 12),
                          onSelected: (value) {
                            AppLog.instance.trace(
                              "lib/pages/shell_page.dart::_ShellPageState.build.closure#1.closure#1",
                            );

                            if (value == 'mini') {
                              widget.onMiniPlayer!();
                            } else if (value == 'tray') {
                              widget.onTray?.call();
                            } else {
                              widget.runtime.requestExit?.call();
                            }
                          },
                          itemBuilder: (_) {
                            AppLog.instance.trace(
                              "lib/pages/shell_page.dart::_ShellPageState.build.closure#1.closure#2",
                            );
                            return [
                              const PopupMenuItem(
                                value: 'mini',
                                child: Text('收起到小窗'),
                              ),
                              if (widget.onTray != null)
                                const PopupMenuItem(
                                  value: 'tray',
                                  child: Text('收起到托盘'),
                                ),
                              const PopupMenuItem(
                                value: 'exit',
                                child: Text('彻底退出'),
                              ),
                            ];
                          },
                        ),
                    ],
                  )
                : null,
            body: Stack(
              fit: StackFit.expand,
              children: [
                SafeArea(
                  top: !usesWindowHeader,
                  bottom: useRail,
                  child: Row(
                    children: [
                      if (useRail)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                          child: LiquidGlassSurface(
                            tone: GlassTone.chrome,
                            sigma: 22,
                            edge: GlassEdge.none,
                            borderRadius: BorderRadius.circular(28),
                            key: const ValueKey('shellNavigation'),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.asset(
                                        'assets/branding/xmair_icon.png',
                                        width: 30,
                                        height: 30,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: NavigationRail(
                                      extended: expandedRail,
                                      minWidth: 64,
                                      minExtendedWidth: 164,
                                      groupAlignment: 0,
                                      scrollable: true,
                                      labelType: expandedRail
                                          ? NavigationRailLabelType.none
                                          : NavigationRailLabelType.all,
                                      backgroundColor: Colors.transparent,
                                      selectedLabelTextStyle: railLabelStyle
                                          ?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                      unselectedLabelTextStyle: railLabelStyle
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                      indicatorColor: colors.primary.withValues(
                                        alpha:
                                            theme.brightness == Brightness.dark
                                            ? 0.24
                                            : 0.14,
                                      ),
                                      selectedIconTheme: IconThemeData(
                                        color: colors.primary,
                                        size: 22,
                                      ),
                                      unselectedIconTheme: IconThemeData(
                                        color: colors.onSurfaceVariant,
                                        size: 22,
                                      ),
                                      onDestinationSelected: _select,
                                      selectedIndex: _selectedIndex,
                                      destinations: _destinations.map((
                                        destination,
                                      ) {
                                        AppLog.instance.trace(
                                          "lib/pages/shell_page.dart::_ShellPageState.build.closure#1.closure#3",
                                        );

                                        return NavigationRailDestination(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          label: Text(
                                            destination.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: expandedRail
                                                ? TextAlign.start
                                                : TextAlign.center,
                                          ),
                                          icon: Icon(destination.icon),
                                          selectedIcon: Icon(
                                            destination.selected,
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                  ListenableBuilder(
                                    listenable: widget.runtime,
                                    builder: (context, _) {
                                      final hasTrack =
                                          widget.runtime.player.current !=
                                              null &&
                                          widget.miniPlayerKey != null &&
                                          widget.onExpandPlayer != null;
                                      if (!hasTrack) {
                                        return const SizedBox.shrink();
                                      }
                                      return Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 8,
                                            ),
                                            child: Divider(
                                              height: 1,
                                              color: colors.onSurface
                                                  .withValues(alpha: 0.08),
                                            ),
                                          ),
                                          SizedBox(
                                            width: 54,
                                            height: 54,
                                            child: PlayerPanel(
                                              runtime: widget.runtime,
                                              integratedMini: true,
                                              miniPlayerKey:
                                                  widget.miniPlayerKey,
                                              onExpand: widget.onExpandPlayer,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        key: const ValueKey('shellContent'),
                        child: RepaintBoundary(child: mainContent),
                      ),
                    ],
                  ),
                ),
                if (showFloatingBottomNav)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: RepaintBoundary(
                      child: _XMAirBottomNavigation(
                        destinations: _destinations,
                        selectedIndex: _selectedIndex,
                        onSelected: _select,
                        runtime: widget.runtime,
                        miniPlayerKey: widget.miniPlayerKey,
                        onExpandPlayer: widget.onExpandPlayer,
                      ),
                    ),
                  ),
              ],
            ),
            bottomNavigationBar: useRail || !compact
                ? null
                : Material(
                    child: SafeArea(
                      top: false,
                      child: PopupMenuButton<int>(
                        tooltip: '切换页面',
                        initialValue: _selectedIndex,
                        onSelected: _select,
                        itemBuilder: (_) {
                          AppLog.instance.trace(
                            "lib/pages/shell_page.dart::_ShellPageState.build.closure#1.closure#5",
                          );
                          return [
                            for (
                              var index = 0;
                              index < _destinations.length;
                              index++
                            )
                              PopupMenuItem(
                                value: index,
                                child: Text(_destinations[index].label),
                              ),
                          ];
                        },
                        child: SizedBox(
                          height: 56,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Icon(_destinations[_selectedIndex].selected),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AdaptiveText(
                                    _destinations[_selectedIndex].label,
                                  ),
                                ),
                                const Icon(Icons.unfold_more),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}

class _XMAirBottomNavigation extends StatefulWidget {
  const _XMAirBottomNavigation({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.runtime,
    required this.miniPlayerKey,
    required this.onExpandPlayer,
  });

  final List<({String label, IconData icon, IconData selected})> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final AppRuntime runtime;
  final GlobalKey? miniPlayerKey;
  final VoidCallback? onExpandPlayer;

  @override
  State<_XMAirBottomNavigation> createState() => _XMAirBottomNavigationState();
}

class _XMAirBottomNavigationState extends State<_XMAirBottomNavigation> {
  double? _dragOffset;
  int? _lastDragSlot;
  bool _pressing = false;
  bool _traveling = false;
  Timer? _travelTimer;

  @override
  void dispose() {
    _travelTimer?.cancel();
    super.dispose();
  }

  void _triggerTravelLens() {
    _travelTimer?.cancel();
    if (!_traveling) {
      setState(() => _traveling = true);
    }
    _travelTimer = Timer(const Duration(milliseconds: 420), () {
      if (mounted) setState(() => _traveling = false);
    });
  }

  void _selectDestination(int index) {
    HapticFeedback.selectionClick();
    if (index != widget.selectedIndex) {
      _triggerTravelLens();
    }
    widget.onSelected(index);
  }

  double _slotLeft(int index, double itemWidth, bool hasTrack, double playerWidth) {
    if (!hasTrack) return index * itemWidth;
    return index < 2
        ? index * itemWidth
        : 2 * itemWidth + playerWidth + (index - 2) * itemWidth;
  }

  int _nearestSlot(double left, double itemWidth, bool hasTrack, double playerWidth) {
    var best = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < widget.destinations.length; i++) {
      final dist = (left - _slotLeft(i, itemWidth, hasTrack, playerWidth)).abs();
      if (dist < bestDist) {
        bestDist = dist;
        best = i;
      }
    }
    return best;
  }

  Widget _buildNavRow({
    required bool hasTrack,
    required double playerWidth,
    required Duration duration,
    required bool forceSelected,
  }) {
    return Row(
      children: [
        if (hasTrack) ...[
          for (var index = 0; index < 2; index++)
            Expanded(
              child: _BottomNavigationItem(
                destination: widget.destinations[index],
                selected: widget.selectedIndex == index,
                duration: duration,
                onTap: () => _selectDestination(index),
                compact: true,
              ),
            ),
          SizedBox(width: playerWidth, height: 54),
          for (var index = 2; index < widget.destinations.length; index++)
            Expanded(
              child: _BottomNavigationItem(
                destination: widget.destinations[index],
                selected: widget.selectedIndex == index,
                duration: duration,
                onTap: () => _selectDestination(index),
                compact: true,
              ),
            ),
        ] else
          for (var index = 0; index < widget.destinations.length; index++)
            Expanded(
              child: _BottomNavigationItem(
                destination: widget.destinations[index],
                selected: widget.selectedIndex == index,
                duration: duration,
                onTap: () => _selectDestination(index),
                compact: false,
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final dragging = _dragOffset != null;
    final duration = disableAnim || dragging
        ? Duration.zero
        : const Duration(milliseconds: 360);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = math.min(constraints.maxWidth, 400.0);
          return Center(
            heightFactor: 1,
            child: SizedBox(
              width: maxWidth,
              child: ListenableBuilder(
                listenable: widget.runtime,
                builder: (context, _) {
                  final hasTrack =
                      widget.runtime.player.current != null &&
                      widget.miniPlayerKey != null &&
                      widget.onExpandPlayer != null;
                  const playerWidth = 72.0;
                  const hPad = 6.0;
                  const vPad = 5.0;
                  final innerWidth = maxWidth - hPad * 2;
                  final itemWidth = hasTrack
                      ? (innerWidth - playerWidth) / widget.destinations.length
                      : innerWidth / widget.destinations.length;
                  final restLeft = _slotLeft(
                    widget.selectedIndex,
                    itemWidth,
                    hasTrack,
                    playerWidth,
                  );
                  final indicatorLeft = (_dragOffset ?? restLeft).clamp(
                    0.0,
                    math.max(0.0, innerWidth - itemWidth),
                  );

                  return Listener(
                    onPointerDown: (_) => setState(() => _pressing = true),
                    onPointerUp: (_) => setState(() => _pressing = false),
                    onPointerCancel: (_) => setState(() => _pressing = false),
                    child: GestureDetector(
                      onHorizontalDragStart: (_) {
                        HapticFeedback.selectionClick();
                        _lastDragSlot = widget.selectedIndex;
                        setState(() => _dragOffset = restLeft);
                      },
                      onHorizontalDragUpdate: (details) {
                        final next =
                            ((_dragOffset ?? restLeft) + details.delta.dx)
                                .clamp(
                                  0.0,
                                  math.max(0.0, innerWidth - itemWidth),
                                )
                                .toDouble();
                        final slot = _nearestSlot(
                          next,
                          itemWidth,
                          hasTrack,
                          playerWidth,
                        );
                        if (slot != _lastDragSlot) {
                          _lastDragSlot = slot;
                          HapticFeedback.selectionClick();
                        }
                        setState(() => _dragOffset = next);
                      },
                      onHorizontalDragEnd: (details) {
                        final current = _dragOffset ?? restLeft;
                        final vx = details.primaryVelocity ?? 0;
                        int target;
                        if (vx.abs() > 260) {
                          target = (widget.selectedIndex + (vx > 0 ? 1 : -1))
                              .clamp(0, widget.destinations.length - 1);
                        } else {
                          target = _nearestSlot(
                            current,
                            itemWidth,
                            hasTrack,
                            playerWidth,
                          );
                        }
                        _lastDragSlot = null;
                        setState(() => _dragOffset = null);
                        if (target != widget.selectedIndex) {
                          _selectDestination(target);
                        }
                      },
                      onHorizontalDragCancel: () {
                        _lastDragSlot = null;
                        setState(() => _dragOffset = null);
                      },
                    child: LiquidGlass(
                      style: LiquidGlassStyle.pill(colors),
                      borderRadius: BorderRadius.circular(32),
                      shadows: [
                        BoxShadow(
                          color: colors.shadow.withValues(
                            alpha: dark ? 0.24 : 0.08,
                          ),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                      child: SizedBox(
                        height: 64,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: hPad,
                            vertical: vPad,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(27),
                            child: Stack(
                              clipBehavior: Clip.hardEdge,
                              children: [
                                // 唯一悬浮液态玻璃透镜（按下/切换/拖动时浮起为 FlClash 水珠强折射透镜）
                                AnimatedPositioned(
                                  duration: duration,
                                  curve: Curves.easeOutCubic,
                                  left: indicatorLeft + 2,
                                  top: 1,
                                  bottom: 1,
                                  width: math.max(0.0, itemWidth - 4),
                                  child: IgnorePointer(
                                    child: AnimatedScale(
                                      scale:
                                          (dragging || _pressing || _traveling)
                                          ? 1.04
                                          : 1.0,
                                      duration: const Duration(
                                        milliseconds: 160,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      child: LiquidGlassDroplet(
                                        tintColor: colors.primary,
                                        borderRadius: 27,
                                        lifted:
                                            dragging ||
                                            _pressing ||
                                            _traveling,
                                      ),
                                    ),
                                  ),
                                ),
                              // 唯一一份清晰锐利的导航图标层
                              _buildNavRow(
                                hasTrack: hasTrack,
                                playerWidth: playerWidth,
                                duration: duration,
                                forceSelected: false,
                              ),
                              // 中央纯圆形封面入口（置顶确保随时可点击展开）
                              if (hasTrack)
                                Align(
                                  alignment: Alignment.center,
                                  child: SizedBox(
                                    width: playerWidth,
                                    height: 54,
                                    child: PlayerPanel(
                                      runtime: widget.runtime,
                                      integratedMini: true,
                                      miniPlayerKey: widget.miniPlayerKey,
                                      onExpand: widget.onExpandPlayer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BottomNavigationItem extends StatelessWidget {
  const _BottomNavigationItem({
    required this.destination,
    required this.selected,
    required this.duration,
    required this.onTap,
    required this.compact,
  });

  final ({String label, IconData icon, IconData selected}) destination;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Tooltip(
        message: destination.label,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: onTap,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.08 : 1.0,
                    duration: duration,
                    curve: Curves.easeOutBack,
                    child: Icon(
                      selected ? destination.selected : destination.icon,
                      size: compact ? 23 : 22,
                      color: selected
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                  if (!compact) const SizedBox(height: 2),
                  if (!compact)
                    AnimatedDefaultTextStyle(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      style: theme.textTheme.labelSmall!.copyWith(
                        fontSize: 11,
                        color: selected
                            ? colors.primary
                            : colors.onSurfaceVariant,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                      child: Text(destination.label),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cross-fades destinations without replacing their state or scroll positions.
class _ShellPageStack extends StatefulWidget {
  const _ShellPageStack({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_ShellPageStack> createState() {
    AppLog.instance.trace(
      "lib/pages/shell_page.dart::_ShellPageStack.createState",
    );
    return _ShellPageStackState();
  }
}

class _ShellPageStackState extends State<_ShellPageStack> {
  final _leaving = <int>{};
  bool _disableAnimations = false;

  @override
  void didChangeDependencies() {
    AppLog.instance.trace(
      "lib/pages/shell_page.dart::_ShellPageStackState.didChangeDependencies",
    );

    super.didChangeDependencies();
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled != _disableAnimations) {
      _disableAnimations = disabled;
      _leaving.clear();
    }
  }

  @override
  void didUpdateWidget(covariant _ShellPageStack oldWidget) {
    AppLog.instance.trace(
      "lib/pages/shell_page.dart::_ShellPageStackState.didUpdateWidget",
    );

    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      if (!_disableAnimations) _leaving.add(oldWidget.index);
      _leaving.remove(widget.index);
    }
  }

  void _finishTransition(int index) {
    AppLog.instance.trace(
      "lib/pages/shell_page.dart::_ShellPageStackState._finishTransition",
    );

    if (!mounted || index == widget.index || !_leaving.contains(index)) return;
    setState(() {
      AppLog.instance.trace(
        "lib/pages/shell_page.dart::_ShellPageStackState._finishTransition.closure#1",
      );
      _leaving.remove(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      "lib/pages/shell_page.dart::_ShellPageStackState.build",
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var index = 0; index < widget.children.length; index++)
          Offstage(
            offstage: index != widget.index && !_leaving.contains(index),
            child: TickerMode(
              enabled: index == widget.index || _leaving.contains(index),
              child: ExcludeFocus(
                excluding: index != widget.index,
                child: ExcludeSemantics(
                  excluding: index != widget.index,
                  child: IgnorePointer(
                    ignoring: index != widget.index,
                    child: AnimatedOpacity(
                      opacity: index == widget.index ? 1 : 0,
                      duration: _disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      onEnd: () {
                        AppLog.instance.trace(
                          "lib/pages/shell_page.dart::_ShellPageStackState.build.closure#1",
                        );
                        _finishTransition(index);
                      },
                      child: RepaintBoundary(
                        // Keep portal children under the same visibility and
                        // semantics gates as their page while it fades out.
                        child: Overlay.wrap(child: widget.children[index]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

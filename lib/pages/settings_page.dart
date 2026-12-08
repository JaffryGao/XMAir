// Wide/narrow settings layout adapted from PiliPlus
// lib/pages/setting/view.dart, commit
// d9e9626f1a3f89cd9ca85e18f61aaba02634e12a (GNU GPL v3).
// Source: https://github.com/bggRGjQaUbCoE/PiliPlus
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path/path.dart' as p;

import '../common/theme.dart';
import '../common/widgets/adaptive_text.dart';
import '../common/widgets/app_header.dart';
import '../common/widgets/liquid_glass_surface.dart';
import '../services/app_runtime.dart';
import '../services/app_log.dart';
import '../storage/app_storage.dart';
import '../services/update_service.dart';
import 'account_page.dart';
import 'backup_page.dart';
import 'download_settings_page.dart';
import 'playback_settings_page.dart';
import 'window_close_preferences.dart';

enum _SettingsSection {
  account,
  download,
  playback,
  appearance,
  backup,
  about,
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    required this.appearance,
    required this.runtime,
    required this.updates,
    super.key,
  });

  final AppAppearance appearance;
  final AppRuntime runtime;
  final UpdateService updates;

  @override
  State<SettingsPage> createState() {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::SettingsPage.createState",
    );
    return _SettingsPageState();
  }
}

class _SettingsPageState extends State<SettingsPage> {
  _SettingsSection _section = _SettingsSection.appearance;

  static const _items = [
    (
      title: '账号',
      icon: Icons.person_outline,
      section: _SettingsSection.account,
    ),
    (
      title: '播放',
      icon: Icons.headphones_outlined,
      section: _SettingsSection.playback,
    ),
    (
      title: '下载',
      icon: Icons.download_outlined,
      section: _SettingsSection.download,
    ),
    (
      title: '外观',
      icon: Icons.palette_outlined,
      section: _SettingsSection.appearance,
    ),
    (
      title: '备份与恢复',
      icon: Icons.settings_backup_restore,
      section: _SettingsSection.backup,
    ),
    (title: '关于', icon: Icons.info_outline, section: _SettingsSection.about),
  ];

  Widget _detail(_SettingsSection section) {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_SettingsPageState._detail",
    );
    return switch (section) {
      _SettingsSection.download => DownloadSettingsPage(
        runtime: widget.runtime,
      ),
      _SettingsSection.playback => PlaybackSettingsPage(
        runtime: widget.runtime,
        embedded: true,
      ),
      _SettingsSection.account => AccountPage(
        storage: widget.runtime.storage,
        accounts: widget.runtime.accounts,
        onChanged: widget.runtime.changed,
        updates: widget.runtime,
        queryQuota: widget.runtime.ledger.queryQuota,
      ),
      _SettingsSection.backup => BackupPage(
        runtime: widget.runtime,
        onChanged: widget.appearance.reload,
      ),
      _SettingsSection.appearance => _AppearanceSettings(
        appearance: widget.appearance,
        runtime: widget.runtime,
      ),
      _SettingsSection.about => _AboutSettings(updates: widget.updates),
    };
  }

  void _open(_SettingsSection section, String title, bool wide) {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_SettingsPageState._open",
    );

    if (wide) {
      setState(() {
        AppLog.instance.trace(
          "lib/pages/settings_page.dart::_SettingsPageState._open.closure#1",
        );
        _section = section;
      });
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: '/settings/${section.name}'),
          builder: (context) {
            AppLog.instance.trace(
              "lib/pages/settings_page.dart::_SettingsPageState._open.closure#2",
            );
            return XMAirBackdrop(
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppHeader(title: AdaptiveText(title)),
                body: SafeArea(child: _detail(section)),
              ),
            );
          },
        ),
      );
    }
  }

  Widget _list(bool wide) {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_SettingsPageState._list",
    );

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        wide ? 20 : 16,
        wide ? 14 : 10,
        wide ? 8 : 16,
        24 + bottomInset,
      ),
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(4, 2, 4, wide ? 14 : 14),
          child: Text(
            '设置',
            style: theme.textTheme.headlineLarge?.copyWith(
              fontSize: wide ? 28 : 30,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
        ),
        LiquidGlassCard(
          borderRadius: BorderRadius.circular(24),
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _items.length; i++) ...[
                if (i > 0)
                  wide
                      ? const SizedBox(height: 4)
                      : Divider(
                          height: 1,
                          indent: 58,
                          endIndent: 14,
                          color: colors.onSurface.withValues(
                            alpha: dark ? 0.08 : 0.06,
                          ),
                        ),
                _SettingsNavTile(
                  title: _items[i].title,
                  icon: _items[i].icon,
                  selected: wide && _items[i].section == _section,
                  showChevron: !wide,
                  onTap: () {
                    AppLog.instance.trace(
                      "lib/pages/settings_page.dart::_SettingsPageState._list.closure#1",
                    );
                    _open(_items[i].section, _items[i].title, wide);
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_SettingsPageState.build",
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        AppLog.instance.trace(
          "lib/pages/settings_page.dart::_SettingsPageState.build.closure#1",
        );

        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth < 680 ||
            constraints.maxWidth < 260 + 400 * textScale) {
          return _list(false);
        }
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1160),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 272, child: _list(true)),
                const SizedBox(width: 16),
                Expanded(child: _detail(_section)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DiscoverySettings extends StatefulWidget {
  const _DiscoverySettings({required this.runtime});

  final AppRuntime runtime;

  @override
  State<_DiscoverySettings> createState() {
    AppLog.instance.trace(
      'lib/pages/settings_page.dart::_DiscoverySettings.createState',
    );
    return _DiscoverySettingsState();
  }
}

class _DiscoverySettingsState extends State<_DiscoverySettings> {
  bool _saving = false;
  String? _error;
  bool? _draft;

  Future<void> _save(bool value) {
    AppLog.instance.trace(
      'lib/pages/settings_page.dart::_DiscoverySettingsState._save',
    );
    return AppLog.instance.runWithErrorScope(() async {
      AppLog.instance.trace(
        'lib/pages/settings_page.dart::_DiscoverySettingsState._save.closure#1',
      );
      if (_saving) return;
      setState(() {
        AppLog.instance.trace(
          'lib/pages/settings_page.dart::_DiscoverySettingsState._save.closure#1.closure#1',
        );
        _saving = true;
        _draft = value;
        _error = null;
      });
      try {
        await widget.runtime.setShowHotWords(value);
      } catch (error, stack) {
        if (!(error is StorageException &&
                const {'too_large', 'secret_in_state'}.contains(error.code)) &&
            !AppLog.instance.errorWasRecorded(error)) {
          AppLog.instance.write(
            AppLogLevel.error,
            'settings',
            'Saving discovery preference failed',
            error: error,
            stackTrace: stack,
            promptUser: true,
          );
        }
        if (mounted) {
          setState(() {
            AppLog.instance.trace(
              'lib/pages/settings_page.dart::_DiscoverySettingsState._save.closure#1.closure#2',
            );
            _error = '设置保存失败，原设置已保留';
          });
        }
      } finally {
        if (mounted) {
          setState(() {
            AppLog.instance.trace(
              'lib/pages/settings_page.dart::_DiscoverySettingsState._save.closure#1.closure#3',
            );
            _saving = false;
            _draft = null;
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      'lib/pages/settings_page.dart::_DiscoverySettingsState.build',
    );
    return ListenableBuilder(
      listenable: widget.runtime,
      builder: (context, _) {
        AppLog.instance.trace(
          'lib/pages/settings_page.dart::_DiscoverySettingsState.build.closure#1',
        );
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: EdgeInsets.all(
                MediaQuery.sizeOf(context).width < 700 ? 12 : 24,
              ),
              children: [
                AdaptiveText(
                  '搜索与发现',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 24),
                Card(
                  child: SwitchListTile.adaptive(
                    key: const ValueKey('showHotWords'),
                    title: const Text('显示热搜'),
                    value: _draft ?? widget.runtime.showHotWords,
                    onChanged: _saving ? null : _save,
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AppearanceSettings extends StatefulWidget {
  const _AppearanceSettings({required this.appearance, required this.runtime});

  final AppAppearance appearance;
  final AppRuntime runtime;

  @override
  State<_AppearanceSettings> createState() {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_AppearanceSettings.createState",
    );
    return _AppearanceSettingsState();
  }
}

class _AppearanceSettingsState extends State<_AppearanceSettings> {
  AppAppearance get appearance {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_AppearanceSettingsState.appearance.get",
    );
    return widget.appearance;
  }

  AppRuntime get runtime {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_AppearanceSettingsState.runtime.get",
    );
    return widget.runtime;
  }

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_AppearanceSettingsState.build",
    );

    return ListenableBuilder(
      listenable: Listenable.merge([appearance, runtime]),
      builder: (context, _) {
        AppLog.instance.trace(
          "lib/pages/settings_page.dart::_AppearanceSettingsState.build.closure#1",
        );
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final dark = theme.brightness == Brightness.dark;
        final currentTrack = runtime.player.current;
        final activePrimary = appearance.effectiveSeedColor;
        final activeSecondary = appearance.effectiveSecondaryColor;
        final wide = MediaQuery.sizeOf(context).width >= 680;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                wide ? 20 : 16,
                wide ? 14 : 10,
                wide ? 20 : 16,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (wide)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 16),
                    child: Text(
                      '外观',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (appearance.error != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 12),
                    child: Text(
                      appearance.error!,
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
                LiquidGlassCard(
                  borderRadius: BorderRadius.circular(24),
                  padding: const EdgeInsets.all(16),
                  tintColor: activePrimary,
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [activePrimary, activeSecondary],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: activePrimary.withValues(alpha: 0.35),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appearance.dynamicArtworkTheme &&
                                      currentTrack != null
                                  ? '正在融合当前专辑氛围'
                                  : 'XMAir 默认静默主题',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              appearance.dynamicArtworkTheme &&
                                      currentTrack != null
                                  ? (currentTrack.album.isNotEmpty
                                      ? currentTrack.album
                                      : currentTrack.title)
                                  : '随日夜模式呈现克制玻璃质感',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsSectionGroup(
                  title: '显示与色彩',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '显示模式',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              height: 40,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerHighest.withValues(
                                  alpha: dark ? 0.52 : 0.65,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                children: [
                                  for (final option in const [
                                    (label: '跟随系统', mode: ThemeMode.system),
                                    (label: '浅色', mode: ThemeMode.light),
                                    (label: '深色', mode: ThemeMode.dark),
                                  ])
                                    Expanded(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          AppLog.instance.trace(
                                            "lib/pages/settings_page.dart::_AppearanceSettingsState.build.closure#1.closure#1",
                                          );
                                          appearance.themeMode = option.mode;
                                        },
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 180,
                                          ),
                                          curve: Curves.easeOutCubic,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color:
                                                appearance.themeMode ==
                                                    option.mode
                                                ? colors.surface
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            boxShadow:
                                                appearance.themeMode ==
                                                    option.mode
                                                ? [
                                                    BoxShadow(
                                                      color: Colors.black
                                                          .withValues(
                                                            alpha: dark
                                                                ? 0.22
                                                                : 0.06,
                                                          ),
                                                      blurRadius: 6,
                                                      offset: const Offset(
                                                        0,
                                                        1,
                                                      ),
                                                    ),
                                                  ]
                                                : const [],
                                          ),
                                          child: Text(
                                            option.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelLarge
                                                ?.copyWith(
                                                  fontSize: 13.5,
                                                  color:
                                                      appearance.themeMode ==
                                                          option.mode
                                                      ? colors.primary
                                                      : colors.onSurfaceVariant,
                                                  fontWeight:
                                                      appearance.themeMode ==
                                                          option.mode
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const _SettingsRowDivider(),
                      _SettingsSwitchRow(
                        title: 'OLED 纯黑',
                        subtitle: '仅深色模式生效，主背景使用纯黑色',
                        value: appearance.oledBlack,
                        onChanged: (value) {
                          AppLog.instance.trace(
                            "lib/pages/settings_page.dart::_AppearanceSettingsState.build.closure#1.closure#2",
                          );
                          appearance.oledBlack = value;
                        },
                      ),
                      const _SettingsRowDivider(),
                      _SettingsSwitchRow(
                        key: const ValueKey('dynamicArtworkThemeSwitch'),
                        title: '跟随当前播放取色',
                        subtitle: '整体融合当前播放封面色彩并自动适配日夜模式',
                        value: appearance.dynamicArtworkTheme,
                        onChanged: (value) {
                          appearance.dynamicArtworkTheme = value;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsSectionGroup(
                  title: '字体大小',
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '字号缩放',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(
                                  alpha: dark ? 0.22 : 0.10,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${(appearance.textScale * 100).round()}%',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            overlayShape: SliderComponentShape.noOverlay,
                          ),
                          child: Slider(
                            label: '${(appearance.textScale * 100).round()}%',
                            semanticFormatterCallback: (value) {
                              AppLog.instance.trace(
                                "lib/pages/settings_page.dart::_AppearanceSettingsState.build.closure#1.closure#8",
                              );
                              return '字号 ${(value * 100).round()}%';
                            },
                            min: 0.8,
                            max: 1.5,
                            divisions: 14,
                            value: appearance.textScale,
                            onChanged: (value) {
                              AppLog.instance.trace(
                                "lib/pages/settings_page.dart::_AppearanceSettingsState.build.closure#1.closure#9",
                              );
                              appearance.textScale = value;
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest.withValues(
                              alpha: dark ? 0.35 : 0.42,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text('文字预览 0123456789'),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '在系统字号基础上调整，仍保留系统无障碍文字缩放。',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (Platform.isWindows) ...[
                  const SizedBox(height: 18),
                  _SettingsSectionGroup(
                    title: '窗口行为',
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: WindowClosePreference(runtime: runtime),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SettingsNavTile extends StatelessWidget {
  const _SettingsNavTile({
    required this.title,
    required this.icon,
    required this.selected,
    required this.showChevron,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool selected;
  final bool showChevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? colors.primary.withValues(alpha: dark ? 0.20 : 0.11)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: selected
                      ? colors.primary
                      : colors.onSurfaceVariant.withValues(
                          alpha: dark ? 0.16 : 0.09,
                        ),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: selected ? colors.onPrimary : colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 15.5,
                    color: selected ? colors.primary : colors.onSurface,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (showChevron)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant.withValues(alpha: 0.65),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSectionGroup extends StatelessWidget {
  const _SettingsSectionGroup({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_SettingsSectionGroup.build",
    );
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: AdaptiveText(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        LiquidGlassCard(
          borderRadius: BorderRadius.circular(22),
          padding: EdgeInsets.zero,
          child: child,
        ),
      ],
    );
  }
}

class _SettingsRowDivider extends StatelessWidget {
  const _SettingsRowDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 16,
      endIndent: 16,
      color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.28),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Switch.adaptive(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    required this.title,
    this.icon,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData? icon;
  final String title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: colors.onSurfaceVariant),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      DefaultTextStyle.merge(
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                        child: subtitle!,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AboutSettings extends StatelessWidget {
  const _AboutSettings({required this.updates});

  final UpdateService updates;

  Future<void> _openContact(BuildContext context, String url) {
    AppLog.instance.trace(
      "lib/pages/settings_page.dart::_AboutSettings._openContact",
    );
    return AppLog.instance.runWithErrorScope(() async {
      AppLog.instance.trace(
        "lib/pages/settings_page.dart::_AboutSettings._openContact.closure#1",
      );

      try {
        if (!await launchUrl(
          Uri.parse(url),
          mode: LaunchMode.externalApplication,
        )) {
          throw const FormatException('无法打开链接');
        }
      } catch (error, stack) {
        if (!AppLog.instance.errorWasRecorded(error)) {
          AppLog.instance.write(
            AppLogLevel.warning,
            'settings',
            'Opening contact link failed',
            error: error,
            stackTrace: stack,
            promptUser: false,
          );
        }
        if (context.mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('无法打开浏览器，请复制链接')));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace("lib/pages/settings_page.dart::_AboutSettings.build");

    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        AppLog.instance.trace(
          "lib/pages/settings_page.dart::_AboutSettings.build.closure#1",
        );
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final wide = MediaQuery.sizeOf(context).width >= 680;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                wide ? 20 : 16,
                wide ? 14 : 10,
                wide ? 20 : 16,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                LiquidGlassCard(
                  borderRadius: BorderRadius.circular(24),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/branding/xmair_icon.png',
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AdaptiveText(
                              'XMAir',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              updates.versionLabel,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsSectionGroup(
                  title: '应用更新',
                  child: Column(
                    children: [
                      _SettingsSwitchRow(
                        title: '启动时自动检查更新',
                        subtitle: '不会自动下载或安装',
                        value: updates.autoCheck,
                        onChanged: updates.setAutoCheck,
                      ),
                      const _SettingsRowDivider(),
                      _SettingsActionRow(
                        icon: Icons.cloud_download_outlined,
                        title: '更新源',
                        subtitle: const Text('GitHub · JaffryGao/XMAir'),
                        trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                        onTap: () async {
                          try {
                            await updates.openReleasePage();
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('无法打开 GitHub 发布页')),
                              );
                            }
                          }
                        },
                      ),
                      const _SettingsRowDivider(),
                      _SettingsActionRow(
                        icon: Icons.system_update_outlined,
                        title: updates.checking ? '正在检查更新…' : '检查更新',
                        subtitle: Text(updates.message ?? '手动检查不受忽略版本限制'),
                        trailing: updates.checking
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.chevron_right_rounded, size: 20),
                        onTap: updates.checking
                            ? null
                            : () {
                                AppLog.instance.trace(
                                  "lib/pages/settings_page.dart::_AboutSettings.build.closure#1.closure#2",
                                );
                                updates.check(context, manual: true);
                              },
                      ),
                      if (updates.ignoredVersion != null) ...[
                        const _SettingsRowDivider(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: AdaptiveText(
                                  '已忽略 ${updates.ignoredVersion}',
                                ),
                              ),
                              TextButton(
                                onPressed: updates.clearIgnoredVersion,
                                child: const Text('恢复提醒'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (updates.error != null) ...[
                        const _SettingsRowDivider(),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Text(
                            updates.error!,
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      ],
                      const _SettingsRowDivider(),
                      _SettingsActionRow(
                        icon: Icons.open_in_browser_rounded,
                        title: '官方发布页',
                        subtitle: const SelectableText(
                          'https://github.com/JaffryGao/XMAir/releases/latest',
                        ),
                        trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                        onTap: () {
                          AppLog.instance.trace(
                            "lib/pages/settings_page.dart::_AboutSettings.build.closure#1.closure#3",
                          );
                          _openContact(
                            context,
                            'https://github.com/JaffryGao/XMAir/releases/latest',
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsSectionGroup(
                  title: '开源声明与许可',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '本应用基于 XMPlus 进行深度魔改，界面与 Windows 窗口部分改编自 PiliPlus（GNU GPL v3）。',
                            ),
                            const SizedBox(height: 6),
                            const SelectableText(
                              'https://github.com/bggRGjQaUbCoE/PiliPlus',
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              '液态玻璃抓帧渲染与动效适配自 FlClash / prism_ui（GNU GPL v3）。',
                            ),
                            const SizedBox(height: 6),
                            const SelectableText(
                              'https://github.com/chen08209/FlClash',
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              '底层 ximalaya 协议组件来自 XIAOYA Nano（AGPL-3.0-or-later）。',
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '应用与第三方许可证见“查看许可”，对应源码和构建来源见项目仓库；桌面包另附 LICENSE、NOTICE 和 licenses。',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const _SettingsRowDivider(),
                      _SettingsActionRow(
                        icon: Icons.description_outlined,
                        title: '查看许可',
                        trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                        onTap: () {
                          AppLog.instance.trace(
                            "lib/pages/settings_page.dart::_AboutSettings.build.closure#1.closure#6",
                          );
                          showLicensePage(
                            context: context,
                            applicationName: 'XMAir',
                            applicationIcon: Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.asset(
                                  'assets/branding/xmair_icon.png',
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            applicationVersion: updates.packageInfo?.version,
                          );
                        },
                      ),
                      const _SettingsRowDivider(),
                      _SettingsActionRow(
                        icon: Icons.folder_open_outlined,
                        title: '许可与来源',
                        trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                        onTap: () {
                          AppLog.instance.trace(
                            "lib/pages/settings_page.dart::_AboutSettings.build.closure#1.closure#7",
                          );
                          AppLog.instance.runWithErrorScope(() async {
                            AppLog.instance.trace(
                              "lib/pages/settings_page.dart::_AboutSettings.build.closure#1.closure#7.closure#1",
                            );

                            try {
                              if (Platform.isAndroid) {
                                final version = updates.packageInfo?.version;
                                final ref = version == null
                                    ? 'main'
                                    : 'v$version';
                                if (!await launchUrl(
                                  Uri.https(
                                    'github.com',
                                    '/JaffryGao/XMAir/tree/$ref/licenses/android',
                                  ),
                                  mode: LaunchMode.externalApplication,
                                )) {
                                  throw const FormatException('无法打开来源页面');
                                }
                                return;
                              }
                              final root = p.dirname(Platform.resolvedExecutable);
                              final opener = Platform.isWindows
                                  ? 'explorer.exe'
                                  : Platform.isMacOS
                                  ? 'open'
                                  : 'xdg-open';
                              await Process.start(opener, [root], runInShell: false);
                            } catch (error, stack) {
                              if (!AppLog.instance.errorWasRecorded(error)) {
                                AppLog.instance.write(
                                  AppLogLevel.warning,
                                  'settings',
                                  'Opening licenses failed',
                                  error: error,
                                  stackTrace: stack,
                                  promptUser: false,
                                );
                              }
                              if (context.mounted)
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      '无法打开许可与来源，请查看项目仓库中的 licenses 目录',
                                    ),
                                  ),
                                );
                            }
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

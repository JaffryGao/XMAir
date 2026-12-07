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
        wide ? 16 : 14,
        wide ? 12 : 8,
        wide ? 8 : 14,
        wide ? 16 : 16 + bottomInset,
      ),
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(4, 4, 4, wide ? 12 : 14),
          child: Text(
            '设置',
            style: theme.textTheme.headlineLarge?.copyWith(
              fontSize: wide ? 28 : 30,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
        ),
        LiquidGlassCard(
          borderRadius: BorderRadius.circular(24),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _items.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 58,
                    endIndent: 16,
                    color: colors.onSurface.withValues(alpha: dark ? 0.08 : 0.06),
                  ),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: (wide && _items[i].section == _section
                              ? colors.primary
                              : colors.onSurfaceVariant)
                          .withValues(alpha: dark ? 0.16 : 0.09),
                    ),
                    child: Icon(
                      _items[i].icon,
                      size: 19,
                      color: wide && _items[i].section == _section
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                  title: Text(
                    _items[i].title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: wide && _items[i].section == _section
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                  selected: wide && _items[i].section == _section,
                  selectedTileColor: colors.primary.withValues(
                    alpha: dark ? 0.16 : 0.08,
                  ),
                  trailing: !wide
                      ? Icon(
                          Icons.chevron_right_rounded,
                          color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                        )
                      : null,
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
            constraints.maxWidth < 232 + 420 * textScale) {
          return _list(false);
        }
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 248, child: _list(true)),
                const SizedBox(width: 8),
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
        final currentTrack = runtime.player.current;
        final activePrimary = appearance.effectiveSeedColor;
        final activeSecondary = appearance.effectiveSecondaryColor;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
            AdaptiveText('外观', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            if (appearance.error != null)
              Text(
                appearance.error!,
                style: TextStyle(color: colors.error),
              ),
            const SizedBox(height: 16),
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
            const SizedBox(height: 16),
            _SettingsCard(
              title: '显示模式',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in const [
                        (label: '跟随系统', mode: ThemeMode.system),
                        (label: '浅色', mode: ThemeMode.light),
                        (label: '深色', mode: ThemeMode.dark),
                      ])
                        ChoiceChip(
                          showCheckmark: false,
                          label: Text(
                            option.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          selected: appearance.themeMode == option.mode,
                          onSelected: (_) {
                            AppLog.instance.trace(
                              "lib/pages/settings_page.dart::_AppearanceSettingsState.build.closure#1.closure#1",
                            );
                            appearance.themeMode = option.mode;
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('OLED 纯黑'),
                    subtitle: const Text('仅深色模式生效，主背景使用纯黑色'),
                    value: appearance.oledBlack,
                    onChanged: (value) {
                      AppLog.instance.trace(
                        "lib/pages/settings_page.dart::_AppearanceSettingsState.build.closure#1.closure#2",
                      );
                      appearance.oledBlack = value;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SettingsCard(
              title: '专辑氛围取色',
              child: SwitchListTile.adaptive(
                key: const ValueKey('dynamicArtworkThemeSwitch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('跟随当前播放取色'),
                subtitle: const Text('整体融合当前播放封面色彩并自动适配日夜模式'),
                value: appearance.dynamicArtworkTheme,
                onChanged: (value) {
                  appearance.dynamicArtworkTheme = value;
                },
              ),
            ),
            const SizedBox(height: 16),
            _SettingsCard(
              title: '字号 ${(appearance.textScale * 100).round()}%',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Slider(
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
                  const Text('文字预览 0123456789'),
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
            if (Platform.isWindows) ...[
              const SizedBox(height: 16),
              _SettingsCard(
                title: '窗口',
                child: WindowClosePreference(runtime: runtime),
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

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace("lib/pages/settings_page.dart::_SettingsCard.build");

    return LiquidGlassCard(
      borderRadius: BorderRadius.circular(22),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdaptiveText(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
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
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
            Row(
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
                const SizedBox(width: 12),
                Expanded(
                  child: AdaptiveText(
                    'XMAir',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AdaptiveText(updates.versionLabel),
            const SizedBox(height: 16),
            _SettingsCard(
              title: '应用更新',
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('启动时自动检查更新'),
                    subtitle: const Text('不会自动下载或安装'),
                    value: updates.autoCheck,
                    onChanged: updates.setAutoCheck,
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.cloud_download_outlined),
                    title: const Text('更新源'),
                    subtitle: const Text('GitHub · JaffryGao/XMAir'),
                    trailing: const Icon(Icons.open_in_new_rounded),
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
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.system_update_outlined),
                    title: Text(updates.checking ? '正在检查更新…' : '检查更新'),
                    subtitle: Text(updates.message ?? '手动检查不受忽略版本限制'),
                    trailing: updates.checking
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.chevron_right),
                    onTap: updates.checking
                        ? null
                        : () {
                            AppLog.instance.trace(
                              "lib/pages/settings_page.dart::_AboutSettings.build.closure#1.closure#2",
                            );
                            updates.check(context, manual: true);
                          },
                  ),
                  if (updates.ignoredVersion != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AdaptiveText('已忽略 ${updates.ignoredVersion}'),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            onPressed: updates.clearIgnoredVersion,
                            child: const Text('恢复提醒'),
                          ),
                        ),
                      ],
                    ),
                  if (updates.error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        updates.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('官方发布页'),
                    subtitle: const SelectableText(
                      'https://github.com/JaffryGao/XMAir/releases/latest',
                    ),
                    trailing: IconButton(
                      tooltip: '打开官方发布页',
                      icon: const Icon(Icons.open_in_new),
                      onPressed: () {
                        AppLog.instance.trace(
                          "lib/pages/settings_page.dart::_AboutSettings.build.closure#1.closure#3",
                        );
                        _openContact(
                          context,
                          'https://github.com/JaffryGao/XMAir/releases/latest',
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const _SettingsCard(
              title: '开源声明',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('本应用基于 XMPlus 进行深度魔改，界面与 Windows 窗口部分改编自 PiliPlus（GNU GPL v3）。'),
                  SizedBox(height: 6),
                  SelectableText('https://github.com/bggRGjQaUbCoE/PiliPlus'),
                  SizedBox(height: 12),
                  Text('液态玻璃抓帧渲染与动效适配自 FlClash / prism_ui（GNU GPL v3）。'),
                  SizedBox(height: 6),
                  SelectableText('https://github.com/chen08209/FlClash'),
                  SizedBox(height: 12),
                  Text('底层 ximalaya 协议组件来自 XIAOYA Nano（AGPL-3.0-or-later）。'),
                  SizedBox(height: 8),
                  Text(
                    '应用与第三方许可证见“查看许可”，对应源码和构建来源见项目仓库；桌面包另附 LICENSE、NOTICE 和 licenses。',
                  ),
                ],
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.description_outlined),
              label: const Text('查看许可'),
              onPressed: () {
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
            TextButton.icon(
              icon: const Icon(Icons.folder_open),
              label: const Text('许可与来源'),
              onPressed: () {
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
                      final ref = version == null ? 'main' : 'v$version';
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
                          content: Text('无法打开许可与来源，请查看项目仓库中的 licenses 目录'),
                        ),
                      );
                  }
                });
              },
            ),
          ],
        ),
          ),
        );
      },
    );
  }
}

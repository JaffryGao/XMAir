import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../common/widgets/liquid_glass_surface.dart';
import '../services/app_runtime.dart';
import '../services/app_log.dart';
import '../services/android_background_service.dart';
import '../storage/app_storage.dart';

class DownloadSettingsPage extends StatefulWidget {
  const DownloadSettingsPage({required this.runtime, super.key});
  final AppRuntime runtime;
  @override
  State<DownloadSettingsPage> createState() {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::DownloadSettingsPage.createState",
    );
    return _DownloadSettingsPageState();
  }
}

class _DownloadSettingsPageState extends State<DownloadSettingsPage>
    with WidgetsBindingObserver {
  String? _error;
  int _pendingSaves = 0;
  bool get _saving {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._saving.get",
    );
    return _pendingSaves > 0;
  }

  bool _disposing = false;
  ScaffoldMessengerState? _messenger;
  bool? _batteryExempt;
  bool _requestingBattery = false;
  bool _clearingUrlCache = false;

  @override
  void initState() {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState.initState",
    );

    super.initState();
    if (Platform.isAndroid) {
      WidgetsBinding.instance.addObserver(this);
      _readBatteryStatus();
    }
  }

  @override
  void didChangeDependencies() {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState.didChangeDependencies",
    );

    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState.didChangeAppLifecycleState",
    );

    if (state == AppLifecycleState.resumed) _readBatteryStatus();
  }

  Future<void> _readBatteryStatus() {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._readBatteryStatus",
    );
    return AppLog.instance.runWithErrorScope(() async {
      AppLog.instance.trace(
        "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._readBatteryStatus.closure#1",
      );

      try {
        final exempt =
            await AndroidBackgroundService.batteryOptimizationExempt();
        if (mounted)
          setState(() {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._readBatteryStatus.closure#1.closure#1",
            );
            _batteryExempt = exempt;
          });
      } catch (error, stack) {
        if (!AppLog.instance.errorWasRecorded(error)) {
          AppLog.instance.write(
            AppLogLevel.warning,
            'settings',
            'Reading battery settings failed',
            error: error,
            stackTrace: stack,
            promptUser: false,
          );
        }
        if (mounted)
          setState(() {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._readBatteryStatus.closure#1.closure#2",
            );
            _error = '无法读取电池优化状态：$error';
          });
      }
    });
  }

  Future<void> _requestBatteryExemption() {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._requestBatteryExemption",
    );
    return AppLog.instance.runWithErrorScope(() async {
      AppLog.instance.trace(
        "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._requestBatteryExemption.closure#1",
      );

      if (_requestingBattery) return;
      setState(() {
        AppLog.instance.trace(
          "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._requestBatteryExemption.closure#1.closure#1",
        );
        _requestingBattery = true;
      });
      try {
        await AndroidBackgroundService.requestBatteryOptimizationExemption();
        await _readBatteryStatus();
      } catch (error, stack) {
        if (!AppLog.instance.errorWasRecorded(error)) {
          AppLog.instance.write(
            AppLogLevel.warning,
            'settings',
            'Opening battery settings failed',
            error: error,
            stackTrace: stack,
            promptUser: false,
          );
        }
        if (mounted)
          setState(() {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._requestBatteryExemption.closure#1.closure#2",
            );
            _error = '无法打开系统电池优化申请：$error';
          });
      } finally {
        if (mounted)
          setState(() {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._requestBatteryExemption.closure#1.closure#3",
            );
            _requestingBattery = false;
          });
      }
    });
  }

  @override
  void dispose() {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState.dispose",
    );

    _disposing = true;
    if (Platform.isAndroid) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Map get _settings {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._settings.get",
    );
    return (widget.runtime.storage.state['settings'] as Map)['download']
            as Map? ??
        const {};
  }

  Future<void> _set(String key, Object value) {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._set",
    );
    return _save({key: value});
  }

  Future<void> _save(Map<String, Object> values) {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._save",
    );
    return AppLog.instance.runWithErrorScope(() async {
      AppLog.instance.trace(
        "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._save.closure#1",
      );

      if (values.isEmpty) return;
      ++_pendingSaves;
      if (mounted && !_disposing)
        setState(() {
          AppLog.instance.trace(
            "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._save.closure#1.closure#1",
          );
          _error = null;
        });
      try {
        await widget.runtime.storage.transaction((state) {
          AppLog.instance.trace(
            "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._save.closure#1.closure#2",
          );

          final settings = state['settings'] as Map;
          final download = settings.putIfAbsent('download', () {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._save.closure#1.closure#2.closure#1",
            );
            return <String, dynamic>{};
          }) as Map;
          download.addAll(values);
        });
        widget.runtime.changed();
      } catch (error, stack) {
        if (!(error is StorageException &&
                const {'too_large', 'secret_in_state'}.contains(error.code)) &&
            !AppLog.instance.errorWasRecorded(error)) {
          AppLog.instance.write(
            AppLogLevel.error,
            'settings',
            'Saving download settings failed',
            error: error,
            stackTrace: stack,
            promptUser: true,
          );
        }
        if (mounted && !_disposing) {
          setState(() {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._save.closure#1.closure#3",
            );

            _error = '设置保存失败，请重新修改后重试';
          });
        } else if (_messenger?.mounted == true) {
          _messenger!.showSnackBar(
            const SnackBar(content: Text('下载设置保存失败，请返回设置页重试')),
          );
        }
      } finally {
        --_pendingSaves;
        if (mounted && !_disposing)
          setState(() {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._save.closure#1.closure#4",
            );
          });
      }
    });
  }

  Future<void> _directory() {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._directory",
    );
    return AppLog.instance.runWithErrorScope(() async {
      AppLog.instance.trace(
        "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._directory.closure#1",
      );

      try {
        final directory = await FilePicker.getDirectoryPath(
          dialogTitle: '选择下载目录',
        );
        if (directory != null && mounted)
          await _set('rootDirectory', directory);
      } catch (error, stack) {
        if (!AppLog.instance.errorWasRecorded(error)) {
          AppLog.instance.write(
            AppLogLevel.error,
            'settings',
            'Choosing download directory failed',
            error: error,
            stackTrace: stack,
            promptUser: true,
          );
        }
        if (mounted)
          setState(() {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._directory.closure#1.closure#1",
            );
            _error = '无法选择下载目录，请重试';
          });
      }
    });
  }

  Future<void> _clearUrlCache() {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._clearUrlCache",
    );
    return AppLog.instance.runWithErrorScope(() async {
      AppLog.instance.trace(
        "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._clearUrlCache.closure#1",
      );

      if (_clearingUrlCache) return;
      setState(() {
        AppLog.instance.trace(
          "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._clearUrlCache.closure#1.closure#1",
        );

        _clearingUrlCache = true;
        _error = null;
      });
      try {
        final runtime = widget.runtime;
        await Future.wait([
          runtime.anonymous.clearUrlCache(),
          for (final id in runtime.accounts.accountIds)
            runtime.accounts.clientFor(id).clearUrlCache(),
        ]);
        if (mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('已清除所有 URL 缓存')));
      } catch (error, stack) {
        if (!AppLog.instance.errorWasRecorded(error)) {
          AppLog.instance.write(
            AppLogLevel.warning,
            'settings',
            'Clearing URL cache failed',
            error: error,
            stackTrace: stack,
            promptUser: false,
          );
        }
        if (mounted)
          setState(() {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._clearUrlCache.closure#1.closure#2",
            );
            _error = 'URL 缓存清除失败：$error';
          });
      } finally {
        if (mounted)
          setState(() {
            AppLog.instance.trace(
              "lib/pages/download_settings_page.dart::_DownloadSettingsPageState._clearUrlCache.closure#1.closure#3",
            );
            _clearingUrlCache = false;
          });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      "lib/pages/download_settings_page.dart::_DownloadSettingsPageState.build",
    );
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final horizontalPad = MediaQuery.sizeOf(context).width < 320 ? 10.0 : 16.0;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            12,
            horizontalPad,
            bottomInset + 32,
          ),
          children: [
            if (_saving)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: colors.error),
                ),
              ),
            LiquidGlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('存储与音质', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  SelectableText(
                    _settings['rootDirectory'] as String? ?? '首次下载时使用系统下载目录',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _directory,
                    icon: const Icon(Icons.folder_open),
                    label: const Text('选择目录'),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('按专辑建立文件夹'),
                    value: _settings['albumFolders'] as bool? ?? true,
                    onChanged: (value) {
                      AppLog.instance.trace(
                        "lib/pages/download_settings_page.dart::_DownloadSettingsPageState.build.closure#1",
                      );
                      _set('albumFolders', value);
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '下载音质',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _settings['quality'] as String? ?? 'auto',
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: 'auto', child: Text('自动（优先最高音质）')),
                      DropdownMenuItem(
                        value: 'm4a_128',
                        child: Text('M4A 128 kbps'),
                      ),
                      DropdownMenuItem(
                        value: 'm4a_64',
                        child: Text('M4A 64 kbps'),
                      ),
                      DropdownMenuItem(
                        value: 'mp3_64',
                        child: Text('MP3 64 kbps'),
                      ),
                      DropdownMenuItem(
                        value: 'mp3_32',
                        child: Text('MP3 32 kbps'),
                      ),
                      DropdownMenuItem(
                        value: 'm4a_24',
                        child: Text('M4A 24 kbps'),
                      ),
                    ],
                    onChanged: (value) {
                      AppLog.instance.trace(
                        "lib/pages/download_settings_page.dart::_DownloadSettingsPageState.build.closure#2",
                      );

                      if (value != null) _set('quality', value);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            LiquidGlassCard(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                shape: const Border(),
                collapsedShape: const Border(),
                title: Text('高级设置', style: theme.textTheme.titleMedium),
                subtitle: Text(
                  '缓存清理与后台运行权限',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                children: [
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.link_off),
                    title: Text('播放地址缓存'),
                    subtitle: Text('清除所有账号及匿名播放地址，下次使用时重新获取；不删除已下载音频。'),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _clearingUrlCache ? null : _clearUrlCache,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(_clearingUrlCache ? '正在清除…' : '清除所有 URL 缓存'),
                    ),
                  ),
                  if (Platform.isAndroid) ...[
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.battery_saver_outlined),
                      title: const Text('后台运行 / 电池优化'),
                      subtitle: Text(
                        _batteryExempt == null
                            ? '正在读取系统状态…'
                            : _batteryExempt!
                            ? '已忽略电池优化。下载仍受系统后台启动限制和 Android 15+ 下载服务时限约束。'
                            : '尚未忽略电池优化。下载时使用进度通知；系统仍可能限制后台运行。',
                      ),
                      isThreeLine: true,
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: _requestingBattery || _batteryExempt != false
                            ? null
                            : _requestBatteryExemption,
                        icon: const Icon(Icons.open_in_new),
                        label: Text(
                          _batteryExempt == true ? '已获系统豁免' : '申请忽略电池优化',
                        ),
                      ),
                    ),
                    ValueListenableBuilder<String?>(
                      valueListenable: AndroidBackgroundService.error,
                      builder: (context, message, _) {
                        AppLog.instance.trace(
                          "lib/pages/download_settings_page.dart::_DownloadSettingsPageState.build.closure#9",
                        );
                        return message == null
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  message,
                                  style: TextStyle(color: colors.error),
                                ),
                              );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

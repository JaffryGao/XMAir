import 'package:flutter/material.dart';

import '../../services/app_log.dart';
import 'adaptive_text.dart';
import 'xmair_dialog.dart';

class ContentPaging extends StatelessWidget {
  const ContentPaging({
    required this.page,
    required this.total,
    required this.pageSize,
    required this.busy,
    required this.onPage,
    super.key,
  });
  final int page, total, pageSize;
  final bool busy;
  final Future<void> Function(int) onPage;

  Future<void> _jumpToPage(BuildContext context) async {
    AppLog.instance.trace(
      'lib/common/widgets/content_paging.dart::ContentPaging._jumpToPage',
    );

    final last = (total / pageSize).ceil().clamp(1, 10000);
    final form = GlobalKey<FormState>();
    var selected = page;
    final target = await showDialog<int>(
      context: context,
      builder: (context) {
        AppLog.instance.trace(
          'lib/common/widgets/content_paging.dart::ContentPaging._jumpToPage.closure#1',
        );

        void submit() {
          AppLog.instance.trace(
            'lib/common/widgets/content_paging.dart::ContentPaging._jumpToPage.closure#1.submit',
          );

          if (!form.currentState!.validate()) return;
          form.currentState!.save();
          Navigator.of(context).pop(selected);
        }

        return XMAirDialog(
          maxWidth: 340,
          icon: const XMAirDialogBadge(icon: Icons.swap_horiz_rounded),
          title: const Text('跳转页码'),
          subtitle: Text('共 $last 页'),
          content: Form(
            key: form,
            child: TextFormField(
              initialValue: '$page',
              autofocus: true,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: '1–$last',
                filled: true,
                fillColor: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.045),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
              validator: (value) {
                AppLog.instance.trace(
                  'lib/common/widgets/content_paging.dart::ContentPaging._jumpToPage.closure#1.closure#1',
                );

                if (value == null || !RegExp(r'^[0-9]+$').hasMatch(value))
                  return '请输入数字页码';
                final number = int.tryParse(value);
                if (number == null || number < 1 || number > last)
                  return '页码须在 1–$last 之间';
                return null;
              },
              onSaved: (value) {
                AppLog.instance.trace(
                  'lib/common/widgets/content_paging.dart::ContentPaging._jumpToPage.closure#1.closure#2',
                );
                selected = int.parse(value!);
              },
              onFieldSubmitted: (_) {
                AppLog.instance.trace(
                  'lib/common/widgets/content_paging.dart::ContentPaging._jumpToPage.closure#1.closure#3',
                );
                submit();
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                AppLog.instance.trace(
                  'lib/common/widgets/content_paging.dart::ContentPaging._jumpToPage.closure#1.closure#4',
                );
                Navigator.of(context).pop();
              },
              child: const Text('取消'),
            ),
            FilledButton(onPressed: submit, child: const Text('跳转')),
          ],
        );
      },
    );
    if (target != null && context.mounted && !busy) await onPage(target);
  }

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      'lib/common/widgets/content_paging.dart::ContentPaging.build',
    );
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final last = (total / pageSize).ceil().clamp(1, 10000);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.35),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '上一页',
                style: IconButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: busy || page <= 1
                    ? null
                    : () {
                        AppLog.instance.trace(
                          'lib/common/widgets/content_paging.dart::ContentPaging.build.closure#1',
                        );
                        onPage(page - 1);
                      },
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: busy
                    ? null
                    : () {
                        AppLog.instance.trace(
                          'lib/common/widgets/content_paging.dart::ContentPaging.build.closure#2',
                        );
                        _jumpToPage(context);
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AdaptiveText(
                        '第 $page / $last 页',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      AdaptiveText(
                        '共 $total 项 · 点击跳转',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: '下一页',
                style: IconButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: busy || page * pageSize >= total
                    ? null
                    : () {
                        AppLog.instance.trace(
                          'lib/common/widgets/content_paging.dart::ContentPaging.build.closure#3',
                        );
                        onPage(page + 1);
                      },
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

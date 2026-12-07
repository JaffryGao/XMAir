import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/app_log.dart';

/// Keeps short player tasks over the current page on both phones and desktops.
Future<T?> showLocalPanel<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  double width = 480,
  double height = 680,
  bool showHeader = true,
}) {
  AppLog.instance.trace("lib/common/widgets/local_panel.dart::showLocalPanel");
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final dark = theme.brightness == Brightness.dark;
  final animationStyle = MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Duration(milliseconds: 180),
          reverseDuration: Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );

  Widget frame(BuildContext context) {
    AppLog.instance.trace(
      "lib/common/widgets/local_panel.dart::showLocalPanel.frame",
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark
            ? (theme.scaffoldBackgroundColor == Colors.black
                  ? const Color(0xFF161616)
                  : colors.surfaceContainerHigh)
            : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: dark ? 0.28 : 0.42),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.36 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              if (showHeader) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '收起$title',
                        onPressed: () {
                          AppLog.instance.trace(
                            "lib/common/widgets/local_panel.dart::showLocalPanel.frame.closure#1",
                          );
                          Navigator.of(context).maybePop();
                        },
                        icon: Icon(
                          MediaQuery.sizeOf(context).width >= 700
                              ? Icons.close_rounded
                              : Icons.keyboard_arrow_down_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  color: colors.onSurface.withValues(alpha: dark ? 0.08 : 0.06),
                ),
              ],
              Expanded(child: builder(context)),
            ],
          ),
        ),
      ),
    );
  }

  if (MediaQuery.sizeOf(context).width >= 700) {
    return showDialog<T>(
      context: context,
      barrierColor: colors.scrim.withValues(alpha: dark ? .28 : .14),
      animationStyle: animationStyle,
      builder: (context) {
        AppLog.instance.trace(
          "lib/common/widgets/local_panel.dart::showLocalPanel.closure#1",
        );
        return Dialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          alignment: Alignment.centerRight,
          insetPadding: const EdgeInsets.fromLTRB(24, 64, 20, 24),
          elevation: 0,
          constraints: BoxConstraints(maxWidth: width),
          child: SizedBox(width: width, height: height, child: frame(context)),
        );
      },
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: animationStyle,
    // Drag dismissal calls pop directly and bypasses forms' saving PopScopes.
    enableDrag: false,
    useSafeArea: true,
    builder: (context) {
      AppLog.instance.trace(
        "lib/common/widgets/local_panel.dart::showLocalPanel.closure#2",
      );
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            AppLog.instance.trace(
              "lib/common/widgets/local_panel.dart::showLocalPanel.closure#2.closure#1",
            );
            return SizedBox(
              height: math.min(height, constraints.maxHeight * 0.9),
              child: frame(context),
            );
          },
        ),
      );
    },
  );
}

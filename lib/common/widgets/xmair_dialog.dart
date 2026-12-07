import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Unified modal dialog matching XMAir's rounded geometry and
/// high-contrast typography without translucent bleed-through.
class XMAirDialog extends StatelessWidget {
  const XMAirDialog({
    this.icon,
    this.title,
    this.subtitle,
    this.content,
    this.actions = const [],
    this.leadingActions = const [],
    this.maxWidth = 440,
    this.contentPadding = const EdgeInsets.fromLTRB(22, 6, 22, 18),
    this.scrollable = true,
    super.key,
  });

  final Widget? icon;
  final Widget? title;
  final Widget? subtitle;
  final Widget? content;
  final List<Widget> actions;
  final List<Widget> leadingActions;
  final double maxWidth;
  final EdgeInsetsGeometry contentPadding;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final viewSize = MediaQuery.sizeOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    final maxHeight = math.max(
      220.0,
      (viewSize.height - insets.bottom) * 0.86,
    );
    final hasHeader = icon != null || title != null || subtitle != null;
    final hasFooter = leadingActions.isNotEmpty || actions.isNotEmpty;

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      constraints: BoxConstraints(
        minWidth: 280,
        maxWidth: math.min(maxWidth, viewSize.width - 32),
        maxHeight: maxHeight,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: dark
              ? (theme.scaffoldBackgroundColor == Colors.black
                    ? const Color(0xFF161616)
                    : colors.surfaceContainerHigh)
              : Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: dark ? 0.28 : 0.42),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.42 : 0.14),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasHeader)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      22,
                      22,
                      22,
                      content == null ? 10 : 8,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (icon != null) ...[
                          icon!,
                          const SizedBox(width: 14),
                        ],
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (title != null)
                                DefaultTextStyle(
                                  style:
                                      (theme.textTheme.titleLarge ??
                                              const TextStyle(fontSize: 20))
                                          .copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: colors.onSurface,
                                            height: 1.25,
                                          ),
                                  child: title!,
                                ),
                              if (subtitle != null) ...[
                                const SizedBox(height: 4),
                                DefaultTextStyle(
                                  style:
                                      (theme.textTheme.bodySmall ??
                                              const TextStyle(fontSize: 12))
                                          .copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                  child: subtitle!,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (content != null)
                  Flexible(
                    fit: FlexFit.loose,
                    child: scrollable
                        ? SingleChildScrollView(
                            padding: hasHeader
                                ? contentPadding
                                : const EdgeInsets.fromLTRB(22, 22, 22, 18),
                            child: DefaultTextStyle(
                              style:
                                  (theme.textTheme.bodyMedium ??
                                          const TextStyle(fontSize: 14))
                                      .copyWith(
                                        color: colors.onSurface,
                                        height: 1.48,
                                      ),
                              child: content!,
                            ),
                          )
                        : Padding(
                            padding: hasHeader
                                ? contentPadding
                                : const EdgeInsets.fromLTRB(22, 22, 22, 18),
                            child: DefaultTextStyle(
                              style:
                                  (theme.textTheme.bodyMedium ??
                                          const TextStyle(fontSize: 14))
                                      .copyWith(
                                        color: colors.onSurface,
                                        height: 1.48,
                                      ),
                              child: content!,
                            ),
                          ),
                  ),
                if (hasFooter) ...[
                  Divider(
                    height: 1,
                    color: colors.onSurface.withValues(alpha: dark ? 0.08 : 0.06),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Row(
                      children: [
                        if (leadingActions.isNotEmpty)
                          Expanded(
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: leadingActions,
                            ),
                          )
                        else
                          const Spacer(),
                        if (actions.isNotEmpty)
                          Flexible(
                            flex: leadingActions.isEmpty ? 0 : 2,
                            child: Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 8,
                              runSpacing: 8,
                              children: actions,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Option list dialog matching XMAir's liquid-glass card style.
class XMAirSimpleDialog extends StatelessWidget {
  const XMAirSimpleDialog({
    required this.children,
    this.title,
    this.icon,
    this.maxWidth = 400,
    super.key,
  });

  final Widget? title;
  final Widget? icon;
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return XMAirDialog(
      icon: icon,
      title: title,
      maxWidth: maxWidth,
      contentPadding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class XMAirDialogOption extends StatelessWidget {
  const XMAirDialogOption({
    required this.child,
    this.onPressed,
    this.leading,
    this.trailing,
    super.key,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 12),
            ],
            Expanded(
              child: DefaultTextStyle(
                style:
                    (theme.textTheme.bodyLarge ??
                            const TextStyle(fontSize: 15))
                        .copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                child: child,
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Circular or squircle icon badge used in dialog headers.
class XMAirDialogBadge extends StatelessWidget {
  const XMAirDialogBadge({
    required this.icon,
    this.color,
    super.key,
  });

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = color ?? colors.primary;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        color: tint.withValues(alpha: dark ? 0.20 : 0.12),
      ),
      child: Icon(icon, size: 21, color: tint),
    );
  }
}

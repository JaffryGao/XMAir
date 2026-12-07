import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Unified modern modal dialog with clean opaque surface, generous spacing,
/// and balanced capsule action buttons.
class XMAirDialog extends StatelessWidget {
  const XMAirDialog({
    this.icon,
    this.title,
    this.subtitle,
    this.content,
    this.actions = const [],
    this.leadingActions = const [],
    this.maxWidth = 420,
    this.contentPadding = const EdgeInsets.fromLTRB(22, 4, 22, 18),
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
      240.0,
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
            color: colors.outlineVariant.withValues(alpha: dark ? 0.28 : 0.36),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.44 : 0.14),
              blurRadius: 30,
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
                      content == null ? 14 : 10,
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
                                            fontWeight: FontWeight.w700,
                                            color: colors.onSurface,
                                            height: 1.25,
                                          ),
                                  child: title!,
                                ),
                              if (subtitle != null) ...[
                                const SizedBox(height: 3),
                                DefaultTextStyle(
                                  style:
                                      (theme.textTheme.bodySmall ??
                                              const TextStyle(fontSize: 12.5))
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
                if (hasFooter)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (actions.length == 2 && leadingActions.isEmpty)
                          Row(
                            children: [
                              Expanded(child: _styleSecondary(context, actions[0])),
                              const SizedBox(width: 10),
                              Expanded(child: _stylePrimary(actions[1])),
                            ],
                          )
                        else if (actions.length == 1 && leadingActions.isEmpty)
                          _stylePrimary(actions[0])
                        else
                          Row(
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
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _styleSecondary(BuildContext context, Widget child) {
    if (child is! TextButton) return child;
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TextButtonTheme(
      data: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 46),
          shape: const StadiumBorder(),
          backgroundColor: colors.onSurface.withValues(alpha: dark ? 0.08 : 0.05),
          foregroundColor: colors.onSurface,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      child: child,
    );
  }

  Widget _stylePrimary(Widget child) {
    return FilledButtonTheme(
      data: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 46),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      child: child,
    );
  }
}

/// Soft rounded container used inside dialogs to group settings, summaries, or notes.
class XMAirDialogCard extends StatelessWidget {
  const XMAirDialogCard({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.color,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color:
            color ??
            (dark
                ? colors.surfaceContainerHighest.withValues(alpha: 0.45)
                : colors.surfaceContainerLowest.withValues(alpha: 0.9)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: dark ? 0.22 : 0.35),
          width: 0.8,
        ),
      ),
      child: child,
    );
  }
}

/// Compact switch row inside dialogs, replacing plain CheckboxListTile.
class XMAirDialogSwitchRow extends StatelessWidget {
  const XMAirDialogSwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: dark ? 0.06 : 0.04),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 19, color: colors.onSurfaceVariant),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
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
          const SizedBox(width: 8),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// Option list dialog matching XMAir's modern card style.
class XMAirSimpleDialog extends StatelessWidget {
  const XMAirSimpleDialog({
    required this.children,
    this.title,
    this.subtitle,
    this.icon,
    this.maxWidth = 400,
    super.key,
  });

  final Widget? title;
  final Widget? subtitle;
  final Widget? icon;
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return XMAirDialog(
      icon: icon,
      title: title,
      subtitle: subtitle,
      maxWidth: maxWidth,
      contentPadding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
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
    this.subtitle,
    super.key,
  });

  final Widget child;
  final Widget? subtitle;
  final VoidCallback? onPressed;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: colors.onSurface.withValues(alpha: dark ? 0.05 : 0.035),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DefaultTextStyle(
                        style:
                            (theme.textTheme.bodyLarge ??
                                    const TextStyle(fontSize: 15))
                                .copyWith(
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                        child: child,
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        DefaultTextStyle(
                          style:
                              (theme.textTheme.bodySmall ??
                                      const TextStyle(fontSize: 12))
                                  .copyWith(color: colors.onSurfaceVariant),
                          child: subtitle!,
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Squircle icon badge used in dialog headers.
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
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: tint.withValues(alpha: dark ? 0.20 : 0.12),
      ),
      child: Icon(icon, size: 22, color: tint),
    );
  }
}

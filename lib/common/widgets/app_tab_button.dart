import 'package:flutter/material.dart';

import '../../services/app_log.dart';
import 'liquid_glass_surface.dart';

/// A liquid glass capsule tab with smooth selection transitions.
class AppTabButton extends StatelessWidget {
  const AppTabButton({
    required this.label,
    required this.selected,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      'lib/common/widgets/app_tab_button.dart::AppTabButton.build',
    );

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final borderRadius = BorderRadius.circular(999);

    final content = AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      constraints: const BoxConstraints(minHeight: 40, maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: selected
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.primary.withValues(alpha: dark ? 0.34 : 0.18),
                  colors.primary.withValues(alpha: dark ? 0.20 : 0.10),
                ],
              )
            : LinearGradient(
                colors: [
                  colors.surface.withValues(alpha: dark ? 0.16 : 0.36),
                  colors.surface.withValues(alpha: dark ? 0.10 : 0.24),
                ],
              ),
        border: Border.all(
          color: selected
              ? Colors.white.withValues(alpha: dark ? 0.34 : 0.78)
              : colors.onSurface.withValues(alpha: dark ? 0.08 : 0.06),
          width: 0.9,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: dark ? 0.22 : 0.12),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : const [],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 16,
              color: selected ? colors.primary : colors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: AnimatedDefaultTextStyle(
              duration: duration,
              curve: Curves.easeOutCubic,
              style: theme.textTheme.labelLarge!.copyWith(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? colors.primary : colors.onSurfaceVariant,
              ),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      selected: selected,
      button: true,
      inMutuallyExclusiveGroup: true,
      label: label,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: borderRadius,
            onTap: onPressed,
            child: selected
                ? LiquidGlassSurface(
                    tone: GlassTone.pill,
                    borderRadius: borderRadius,
                    child: content,
                  )
                : content,
          ),
        ),
      ),
    );
  }
}

/// Keeps category rows at one height with horizontal scrolling.
class AppTabStrip extends StatefulWidget {
  const AppTabStrip({required this.children, this.trailing, super.key});

  final List<Widget> children;
  final Widget? trailing;

  @override
  State<AppTabStrip> createState() {
    AppLog.instance.trace(
      'lib/common/widgets/app_tab_button.dart::AppTabStrip.createState',
    );
    return _AppTabStripState();
  }
}

class _AppTabStripState extends State<AppTabStrip> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    AppLog.instance.trace(
      'lib/common/widgets/app_tab_button.dart::_AppTabStripState.dispose',
    );

    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppLog.instance.trace(
      'lib/common/widgets/app_tab_button.dart::_AppTabStripState.build',
    );
    return ShaderMask(
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0.0, 0.92, 1.0],
      ).createShader(rect),
      blendMode: BlendMode.dstIn,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          controller: _scroll,
          primary: false,
          padding: const EdgeInsets.only(right: 20),
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.children.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                widget.children[i],
              ],
              if (widget.trailing != null) ...[
                const SizedBox(width: 6),
                widget.trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

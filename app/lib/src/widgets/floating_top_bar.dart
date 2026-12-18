import 'package:material_ui/material_ui.dart';
import 'package:raillog/src/theme/glass/glass_tokens.dart';
import 'package:raillog/src/widgets/glass/glass_surface.dart';

/// 悬浮顶栏组件离内容区顶部 12，单个组件高 40，组件间距 8。
const double kFloatingTopBarTop = 12.0;
const double kFloatingTopBarHeight = 40.0;
const double kFloatingTopBarGap = 8.0;

/// 单行悬浮顶栏下方需要让出的高度：底部留 12，避免内容/面板贴着组件。
const double kFloatingTopBarClearance =
    kFloatingTopBarTop + kFloatingTopBarHeight + 12;

/// 多行悬浮顶栏下方需要让出的高度。
double floatingTopBarClearance({int rows = 1}) => rows <= 1
    ? kFloatingTopBarClearance
    : kFloatingTopBarTop +
          rows * kFloatingTopBarHeight +
          (rows - 1) * kFloatingTopBarGap +
          12;

/// 单个悬浮圆形按钮：底色与应用常规背景一致，与地图上的全屏按钮同款。
class FloatingPillButton extends StatelessWidget {
  const FloatingPillButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.foregroundColor,
    this.busy = false,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? foregroundColor;
  final bool busy;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final glass = GlassTheme.of(context);
    // 玻璃模式下脚手架背景是透明的，直接拿它当按钮底色会看不见按钮。
    final background = glass.enabled
        ? glass.tokens.solidSurface
        : theme.scaffoldBackgroundColor;
    final enabled = onPressed != null && !busy;
    final iconWidget = badgeCount > 0
        ? Badge.count(count: badgeCount, child: Icon(icon, size: 20))
        : Icon(icon, size: 20);
    return FloatingActionButton.small(
      heroTag: null,
      tooltip: tooltip,
      onPressed: enabled ? onPressed : null,
      backgroundColor: background,
      foregroundColor: enabled
          ? (foregroundColor ?? colors.onSurface)
          : colors.onSurface.withValues(alpha: 0.38),
      child: busy
          ? SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.onSurface,
              ),
            )
          : iconWidget,
    );
  }
}

/// 悬浮标题组件，与 [FloatingPillButton] 同高同圆角。
class FloatingTitlePill extends StatelessWidget {
  const FloatingTitlePill({
    super.key,
    required this.title,
    this.maxWidth = 112,
  });

  final String title;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final glass = GlassTheme.of(context);
    final label = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
    );
    if (glass.enabled) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: GlassSurface(
          // 40 高的药丸，圆角取 barRadius(20) 正好是半高。
          borderRadius: glass.tokens.barRadius,
          elevation: false,
          blur: false,
          child: SizedBox(
            height: kFloatingTopBarHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(widthFactor: 1, child: label),
            ),
          ),
        ),
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Material(
        color: theme.scaffoldBackgroundColor,
        elevation: 6,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Container(
          height: kFloatingTopBarHeight,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(widthFactor: 1, child: label),
        ),
      ),
    );
  }
}

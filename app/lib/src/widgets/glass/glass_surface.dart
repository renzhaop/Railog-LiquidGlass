import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:raillog/src/theme/glass/glass_tokens.dart';

/// 全屏极光渐变背景。
///
/// 全部玻璃层都是拿它当底去模糊的，所以它必须铺在所有页面之下，
/// 并且页面自己的 Scaffold 要透明（见 `AppTheme.build`）。
///
/// 只用渐变、不用实时模糊：中端机上几乎没有开销，还能给玻璃层提供
/// 足够的花纹，让「透明质感」看得出来。
class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = GlassTheme.of(context);
    if (!glass.enabled) return child;
    final tokens = glass.tokens;
    final dark = tokens.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final tertiary = theme.colorScheme.tertiary;
    final glow = dark ? 0.30 : 0.34;

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: tokens.canvasGradient,
            ),
          ),
        ),
        // 两团柔光：用 RadialGradient 淡出，代替昂贵的模糊。
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final blob = width > height ? width * 0.7 : width * 1.15;
            return Stack(
              children: [
                Positioned(
                  left: -blob * 0.25,
                  top: -blob * 0.3,
                  width: blob,
                  height: blob,
                  child: _GlowBlob(
                    color: primary.withValues(alpha: dark ? glow * 0.6 : glow),
                  ),
                ),
                Positioned(
                  right: -blob * 0.3,
                  bottom: -blob * 0.35,
                  width: blob,
                  height: blob,
                  child: _GlowBlob(
                    color: tertiary.withValues(
                      alpha: dark ? glow * 0.45 : glow * 0.7,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        child,
      ],
    );
  }
}

class _GlowBlob extends StatelessWidget {
  const _GlowBlob({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

/// 一块「液态玻璃」。
///
/// 结构：外阴影 → 圆角裁剪 → 背景模糊（可关）→ 半透明渐变底色 →
/// 1px 渐变描边（左上高光、右下淡出）。
///
/// 模糊半径、透明度、圆角、阴影、描边颜色全部来自 [GlassTokens]，
/// 各档 [GlassQuality] 下会自动降级：`low` 档 `blurSigma` 为 0，
/// 这里就不再插 [BackdropFilter]，改用更实的底色，避免掉帧。
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius,
    this.padding,
    this.margin,
    this.blur,
    this.elevation = true,
    this.tint,
    this.edgeColor,
    this.showBorder = true,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final double? borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  /// 是否允许这一层做实时模糊（还要再受全局开关与档位约束）。
  final bool? blur;
  final bool elevation;
  final Color? tint;

  /// 自定义描边色（例如卡片用边框表示「选中」）。留空用 [GlassTokens.border]。
  final Color? edgeColor;
  final bool showBorder;
  final Clip clipBehavior;

  /// 玻璃底色的半透明版本：把外部传入的不透明容器色（如 primaryContainer）
  /// 折算成玻璃能用的透明度，保留色相语义又不挡背景。
  static Color tintedColor(Color color, GlassTokens tokens) {
    if (color.a < 1) return color;
    // 深色下容器色本身已经很沉，透明度可以放大一点；浅色下要更透才看得出玻璃。
    final amount = tokens.brightness == Brightness.dark ? 0.42 : 0.34;
    return color.withValues(alpha: amount);
  }

  @override
  Widget build(BuildContext context) {
    final glass = GlassTheme.of(context);
    final tokens = glass.tokens;
    final radius = borderRadius ?? tokens.cardRadius;
    final shapeRadius = BorderRadius.circular(radius);
    final baseTint = tint ?? tokens.tintStrong;
    final useBlur = (blur ?? true) && glass.blurEnabled;
    // 卡片的模糊半径比整块浮层小一档：面积大，半径给到 16 就容易掉帧。
    final sigma = tokens.blurSigmaCard * tokens.blurScale;

    Widget core = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shapeRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(Colors.white.withValues(alpha: 0.10), baseTint),
            baseTint,
            Color.alphaBlend(tokens.tintThin, baseTint),
          ],
          stops: const [0.0, 0.45, 1.0],
        ),
      ),
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );

    if (useBlur && sigma > 0) {
      core = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: core,
      );
    }

    Widget surface = ClipRRect(
      borderRadius: shapeRadius,
      clipBehavior: clipBehavior,
      child: core,
    );

    if (showBorder) {
      surface = CustomPaint(
        foregroundPainter: _GlassEdgePainter(
          radius: radius,
          highlight: tokens.highlight,
          edge: edgeColor ?? tokens.border,
        ),
        child: surface,
      );
    }

    // 模糊层的重绘代价高：单独隔离，滚动时不必整屏重画。
    if (useBlur) {
      surface = RepaintBoundary(child: surface);
    }

    surface = Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: shapeRadius,
        boxShadow: elevation
            ? [
                BoxShadow(
                  color: tokens.shadow,
                  blurRadius: 20,
                  spreadRadius: -4,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: surface,
    );
    return surface;
  }
}

/// 玻璃边缘的 1px 渐变描边：左上像被灯照到，右下淡出。
class _GlassEdgePainter extends CustomPainter {
  const _GlassEdgePainter({
    required this.radius,
    required this.highlight,
    required this.edge,
  });

  final double radius;
  final Color highlight;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius - 0.5),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [highlight, edge, edge.withValues(alpha: edge.a * 0.5)],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_GlassEdgePainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.highlight != highlight ||
      oldDelegate.edge != edge;
}

/// 玻璃化的「小药丸」：标签、状态、计数用。
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final glass = GlassTheme.of(context);
    if (!glass.enabled) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: color ?? Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(padding: padding, child: child),
      );
    }
    return GlassSurface(
      borderRadius: 999,
      padding: padding,
      elevation: false,
      blur: false,
      tint: color == null
          ? glass.tokens.tintThin
          : GlassSurface.tintedColor(color!, glass.tokens),
      child: child,
    );
  }
}

/// 页面级不透明底色：玻璃模式下改成透明，让全屏渐变背景透出来；
/// 关闭玻璃时保持改造前的 `surfaceContainerLowest`。
Color glassPageBackground(BuildContext context) {
  final glass = GlassTheme.of(context);
  if (glass.enabled) return Colors.transparent;
  return Theme.of(context).colorScheme.surfaceContainerLowest;
}

/// 与 [glassPageBackground] 同源，但给「必须有不透明底」的层用
/// （例如悬浮在内容之上的胶囊、卡片式弹出层）。
Color glassOpaqueSurface(BuildContext context) {
  final glass = GlassTheme.of(context);
  if (glass.enabled) return glass.tokens.solidSurface;
  return Theme.of(context).scaffoldBackgroundColor;
}

/// 底部面板里「贴在面板玻璃上」的条带底色：玻璃模式下透明，露出面板本身。
Color glassSheetSurface(BuildContext context) {
  final glass = GlassTheme.of(context);
  if (glass.enabled) return Colors.transparent;
  return Theme.of(context).colorScheme.surface;
}

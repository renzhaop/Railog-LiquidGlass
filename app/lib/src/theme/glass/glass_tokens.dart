import 'package:material_ui/material_ui.dart';

/// 玻璃层的性能档位：高端机可用大半径实时模糊，中低端机降级。
enum GlassQuality { high, balanced, low }

/// 玻璃的视觉强度：同一套风格下只改透明度系数。
enum GlassIntensity { subtle, standard, strong }

/// 「液态玻璃」的全部设计 token。
///
/// 颜色、模糊半径、透明度、圆角、阴影、动效时长都收在这里，
/// 页面里不要再写死具体数值，改风格只改这一处。
@immutable
class GlassTokens {
  const GlassTokens({
    required this.brightness,
    required this.quality,
    required this.intensity,
    required this.pageSurface,
    required this.canvasGradient,
    required this.tint,
    required this.tintStrong,
    required this.tintThin,
    required this.border,
    required this.borderStrong,
    required this.highlight,
    required this.shadow,
    required this.blurSigma,
    required this.blurSigmaOverlay,
    required this.blurSigmaCard,
    required this.blurScale,
    required this.cardBlur,
    required this.cardRadius,
    required this.dialogRadius,
    required this.barRadius,
    required this.motion,
    required this.motionFast,
  });

  final Brightness brightness;
  final GlassQuality quality;
  final GlassIntensity intensity;

  /// 需要不透明底色时用（例如悬浮按钮、无玻璃可用时的退路）。
  final Color pageSurface;
  final List<Color> canvasGradient;
  final Color tint;
  final Color tintStrong;
  final Color tintThin;
  final Color border;
  final Color borderStrong;
  final Color highlight;
  final Color shadow;

  final double blurSigma;
  final double blurSigmaOverlay;
  final double blurSigmaCard;
  final double blurScale;
  final bool cardBlur;

  final double cardRadius;
  final double dialogRadius;
  final double barRadius;
  final Duration motion;
  final Duration motionFast;

  /// 合成出来的不透明玻璃色，给必须画在不透明层上的控件用。
  Color get solidSurface => Color.alphaBlend(tintStrong, pageSurface);

  factory GlassTokens.resolve({
    required Brightness brightness,
    GlassQuality quality = GlassQuality.balanced,
    GlassIntensity intensity = GlassIntensity.standard,
    bool cardBlur = false,
  }) {
    final dark = brightness == Brightness.dark;
    final k = switch (intensity) {
      GlassIntensity.subtle => 0.75,
      GlassIntensity.standard => 1.0,
      GlassIntensity.strong => 1.3,
    };
    // 低档位不做实时模糊，用更实在的底色顶上，避免卡片糊成一片。
    final low = quality == GlassQuality.low;
    final baseBlur = switch (quality) {
      GlassQuality.high => 26.0,
      GlassQuality.balanced => 16.0,
      GlassQuality.low => 0.0,
    };
    final boost = low ? 1.55 : 1.0;

    Color alpha(Color c, double a) =>
        c.withValues(alpha: (a * k * boost).clamp(0.0, 0.98).toDouble());

    if (dark) {
      return GlassTokens(
        brightness: brightness,
        quality: quality,
        intensity: intensity,
        pageSurface: const Color(0xFF0A0D14),
        canvasGradient: const [
          Color(0xFF0B0F17),
          Color(0xFF161C2A),
          Color(0xFF0C1017),
        ],
        tint: alpha(Colors.white, 0.07),
        tintStrong: alpha(Colors.white, 0.12),
        tintThin: alpha(Colors.white, 0.05),
        border: Colors.white.withValues(alpha: 0.16),
        borderStrong: Colors.white.withValues(alpha: 0.26),
        highlight: Colors.white.withValues(alpha: 0.38),
        shadow: Colors.black.withValues(alpha: 0.55),
        blurSigma: baseBlur,
        blurSigmaOverlay: baseBlur * 1.4,
        blurSigmaCard: 12,
        blurScale: low ? 0.0 : 1.0,
        cardBlur: cardBlur,
        cardRadius: 22,
        dialogRadius: 26,
        barRadius: 20,
        motion: const Duration(milliseconds: 260),
        motionFast: const Duration(milliseconds: 160),
      );
    }
    return GlassTokens(
      brightness: brightness,
      quality: quality,
      intensity: intensity,
      pageSurface: const Color(0xFFF2F5FB),
      canvasGradient: const [
        Color(0xFFFFFFFF),
        Color(0xFFE7EEFA),
        Color(0xFFF4EDFB),
      ],
      tint: alpha(Colors.white, 0.52),
      tintStrong: alpha(Colors.white, 0.72),
      tintThin: alpha(Colors.white, 0.36),
      border: Colors.white.withValues(alpha: 0.72),
      borderStrong: Colors.white.withValues(alpha: 0.92),
      highlight: Colors.white.withValues(alpha: 0.95),
      shadow: const Color(0xFF0B1B33).withValues(alpha: 0.14),
      blurSigma: baseBlur,
      blurSigmaOverlay: baseBlur * 1.4,
      blurSigmaCard: 12,
      blurScale: low ? 0.0 : 1.0,
      cardBlur: cardBlur,
      cardRadius: 22,
      dialogRadius: 26,
      barRadius: 20,
      motion: const Duration(milliseconds: 260),
      motionFast: const Duration(milliseconds: 160),
    );
  }
}

/// 把 token 挂到 ThemeData 上的入口：`GlassTheme.of(context).tokens`。
@immutable
class GlassTheme extends ThemeExtension<GlassTheme> {
  const GlassTheme({required this.tokens, this.enabled = true});

  final GlassTokens tokens;
  final bool enabled;

  bool get blurEnabled => enabled && tokens.blurScale > 0;

  /// 主题里没挂 [GlassTheme] 时用这个：默认**关闭**玻璃，
  /// 让 widget 测试和孤立预览保持改造前的样子（只有 `main.dart` 会显式开启）。
  static GlassTheme fallback(Brightness brightness) => GlassTheme(
    tokens: GlassTokens.resolve(brightness: brightness),
    enabled: false,
  );

  static GlassTheme of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<GlassTheme>() ??
        GlassTheme.fallback(theme.brightness);
  }

  @override
  GlassTheme copyWith({GlassTokens? tokens, bool? enabled}) => GlassTheme(
    tokens: tokens ?? this.tokens,
    enabled: enabled ?? this.enabled,
  );

  @override
  GlassTheme lerp(ThemeExtension<GlassTheme>? other, double t) {
    if (other is! GlassTheme) return this;
    final target = t < 0.5 ? this : other;
    return GlassTheme(
      tokens: t < 0.5 ? tokens : other.tokens,
      enabled: target.enabled,
    );
  }
}

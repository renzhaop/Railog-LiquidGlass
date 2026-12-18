import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:raillog/src/theme/glass/glass_tokens.dart';

/// 「液态玻璃」外观偏好（开关 / 强度 / 性能档位 / 卡片是否真模糊）。
class GlassSettings extends ChangeNotifier {
  GlassSettings._();

  static final GlassSettings instance = GlassSettings._();

  static const _enabledKey = 'glass_enabled';
  static const _intensityKey = 'glass_intensity';
  static const _qualityKey = 'glass_quality';
  static const _cardBlurKey = 'glass_card_blur';

  SharedPreferences? _preferences;
  bool _enabled = true;
  GlassIntensity _intensity = GlassIntensity.standard;
  GlassQuality _quality = GlassQuality.balanced;
  bool _cardBlur = false;

  bool get enabled => _enabled;
  GlassIntensity get intensity => _intensity;
  GlassQuality get quality => _quality;
  bool get cardBlur => _cardBlur;

  GlassTokens tokensFor(Brightness brightness) => GlassTokens.resolve(
    brightness: brightness,
    quality: _quality,
    intensity: _intensity,
    cardBlur: _cardBlur,
  );

  /// 主题切换/玻璃层过渡的时长，页面里别自己写死毫秒数。
  Duration get motion => tokensFor(Brightness.light).motion;

  GlassTheme themeFor(Brightness brightness) =>
      GlassTheme(tokens: tokensFor(brightness), enabled: _enabled);

  String get qualityLabel => switch (_quality) {
    GlassQuality.high => '高（真模糊，耗电）',
    GlassQuality.balanced => '均衡（推荐）',
    GlassQuality.low => '流畅（不实时模糊）',
  };

  String get intensityLabel => switch (_intensity) {
    GlassIntensity.subtle => '轻',
    GlassIntensity.standard => '标准',
    GlassIntensity.strong => '浓',
  };

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _preferences = prefs;
    _enabled = prefs.getBool(_enabledKey) ?? true;
    _intensity = GlassIntensity.values.firstWhere(
      (value) => value.name == prefs.getString(_intensityKey),
      orElse: () => GlassIntensity.standard,
    );
    _quality = GlassQuality.values.firstWhere(
      (value) => value.name == prefs.getString(_qualityKey),
      orElse: () => GlassQuality.balanced,
    );
    _cardBlur = prefs.getBool(_cardBlurKey) ?? false;
  }

  void setEnabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
    unawaited(_preferences?.setBool(_enabledKey, value));
  }

  void setIntensity(GlassIntensity value) {
    if (_intensity == value) return;
    _intensity = value;
    notifyListeners();
    unawaited(_preferences?.setString(_intensityKey, value.name));
  }

  void setQuality(GlassQuality value) {
    if (_quality == value) return;
    _quality = value;
    notifyListeners();
    unawaited(_preferences?.setString(_qualityKey, value.name));
  }

  void setCardBlur(bool value) {
    if (_cardBlur == value) return;
    _cardBlur = value;
    notifyListeners();
    unawaited(_preferences?.setBool(_cardBlurKey, value));
  }
}

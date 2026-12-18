# RailLog 3.0.0 · 液态玻璃（Liquid Glass）改造说明

> 改造范围：`app/`（Flutter 客户端）。`api/`、`web/`、`tools/` 一行没动。
> 原始版本：RailLog 3.0.0（GPLv3，作者 denglihong2007）。
> 本改造同样以 GPLv3 授权，保留原版权与 `LICENSE.txt`。

---

## 一、项目分析

### 1. 仓库结构

| 目录 | 内容 |
| --- | --- |
| `app/` | Flutter 客户端（Android / iOS / Windows / macOS / Linux 共用一套 UI），本次改动全部在这里 |
| `api/` | ASP.NET Core 后端（账号、云同步） |
| `web/` | Vite + TypeScript 官网 / 分享页 |
| `docs/` | 文档 |
| `tools/` | 辅助脚本 |
| `LICENSE.txt` | GPLv3 全文 |

### 2. 技术栈

- **原生 Flutter，不是 WebView 套壳。** `app/android/` 只是 Kotlin 宿主壳（`MainActivity` + 少量通道）。
- UI：Material 3，依赖包 **`material_ui ^1.11.0`**（注意：不是 `package:flutter/material.dart`，本项目已经从后者迁移到前者，新代码必须写 `import 'package:material_ui/material_ui.dart';`）。
- 状态：轻量方案，`ChangeNotifier` 单例 + `SharedPreferences` 持久化（`lib/src/services/*_settings.dart` 都是一套写法）。
- 本地存储：`sqflite`（`lib/src/services/db_helper.dart`），跨平台用 `sqflite_common_ffi`。
- 地图：**WebView 里跑本地 HTML**（`lib/src/services/map_payload_store.dart` + `app/assets/map`），不是原生地图 SDK。这一点决定了地图面板不能随便用背景模糊（见第五节）。
- 其它：`dynamic_color`（取系统主题色，8 套内置种子色 + 跟随系统）、`flutter_markdown_plus`（更新日志，仍依赖 `package:flutter/material`，靠 `MaterialUiCompatibilityBridge` 兼容）。
- 构建：`flutter build apk --release`，无自定义 Gradle 插件。

### 3. 功能概览

行程记录（车次、区间、席别、票价、正晚点、照片与票根）、12306 导入、邮箱导入、地图足迹与轨迹回放、统计图表、成就与等级、可选云同步与账号、公开主页分享、行程日记与票根生成、导出。

### 4. 改 UI 需要动哪些地方

1. `lib/src/theme/app_theme.dart` —— 主题工厂 `AppTheme.build()`，另有 `AppSpacing` / `AppRadius` / `AppLayout` 三个常量类；8 套主题色在 `services/theme_settings.dart`。
2. `lib/src/widgets/app_card.dart` —— `AppCard` / `AppCard.filled` / `AppCard.outlined`，全项目 100+ 处卡片都走它，**改造的最大杠杆点**。
3. `lib/src/widgets/floating_capsule_navigation_bar.dart`、`floating_top_bar.dart` —— 首页的浮动胶囊底栏和悬浮图标栏。
4. `lib/src/widgets/map_sheet_layout.dart` —— 地图页上可拖拽的底部面板。
5. `lib/src/pages/` —— 20 个页面，其中 `home_page.dart`（3356 行）、`trip_record_details_page.dart`（3696 行）是两个巨型文件，正文里散落着 `ColoredBox` 和 `Scaffold.backgroundColor`。

### 5. 原来丑在哪

- 卡片是实色 `surfaceContainerLow` 平铺，和页面底色只差一点点灰度，没有层次；
- 页面底色一整片 `surfaceContainerLowest`，大屏手机上像一块灰板；
- 胶囊底栏不透明、无描边，浮在地图上像贴了张贴纸；
- 顶栏与地图内容之间没有分隔，滚动时互相干扰。

---

## 二、改造设计

目标是 iOS 26 Liquid Glass 的观感：**极光渐变底 + 半透明磨砂层 + 1px 渐变描边（左上高光、右下淡出）+ 大圆角 + 柔和外阴影 + 分层浮动条**。

落地策略（保证功能与数据零改动）：

1. 新建独立主题层，把颜色 / 模糊 / 透明度 / 圆角 / 阴影 / 动效全部 token 化，页面里不再出现魔法数字；
2. 以 `AppCard` 为杠杆，一处改完全站卡片；
3. 全局极光背景由 `MaterialApp.builder` 注入，`scaffoldBackgroundColor` 置为透明，页面里的实色底改成三个 helper 函数；
4. 顶栏 / 底栏 / 面板 / 弹窗在各自组件内部改，**不动任何调用点**。

---

## 三、新增文件（3 个）

### `lib/src/theme/glass/glass_tokens.dart`

- `enum GlassQuality { high, balanced, low }`：模糊半径 26 / 16 / 0。`low` 档 `blurScale = 0`，**完全不挂 `BackdropFilter`**，并把底色不透明度 ×1.55 补回质感。
- `enum GlassIntensity { subtle, standard, strong }`：透明度系数 0.75 / 1.0 / 1.3。
- `class GlassTokens`：明暗两套 token
  - `canvasGradient` 页面极光底（明：白 → `#E7EEFA` → `#F4EDFB`；暗：`#0B0F17` → `#161C2A` → `#0C1017`）
  - `pageSurface` 兜底不透明底色
  - `tint` / `tintStrong` / `tintThin` 玻璃层底色（深色用 5%~12% 白）
  - `border` / `borderStrong` / `highlight` 描边与高光
  - `shadow` 外阴影
  - `blurSigma` / `blurSigmaOverlay` / `blurSigmaCard` / `blurScale`
  - `cardBlur` 卡片是否真模糊
  - `cardRadius 22` / `dialogRadius 26` / `barRadius 20`
  - `motion 260ms` / `motionFast 160ms`
  - `solidSurface`：合成好的不透明玻璃色，给必须画在不透明层上的控件用
- `class GlassTheme extends ThemeExtension<GlassTheme>`：`GlassTheme.of(context)` 取 token。**主题里没挂扩展时 `enabled = false`**，所以旧的 widget 测试与孤立预览行为与改造前完全一致。

### `lib/src/services/glass_settings.dart`

`GlassSettings` 单例（`ChangeNotifier` + `SharedPreferences`），4 个键：`glass_enabled` / `glass_intensity` / `glass_quality` / `glass_card_blur`。默认：开 · 标准 · 均衡 · 卡片不真模糊。

### `lib/src/widgets/glass/glass_surface.dart`

- `GlassBackground`：全屏三段线性渐变 + 两团 `RadialGradient` 柔光（颜色取主题 `primary` 与 `tertiary`，跟随 8 套主题色与动态取色）。**没有实时模糊**，滚动时不重绘，中端机几乎零开销。
- `GlassSurface`：外阴影 → 圆角裁剪 → 可选 `BackdropFilter` → 半透明渐变 tint → `CustomPaint` 画 1px 渐变描边 → `RepaintBoundary`。圆角、模糊半径、描边颜色全部来自 token；`edgeColor` 可覆盖（卡片用它表达「选中」）。
- `GlassPill`：玻璃药丸标签，给状态 / 计数 / 角标用。
- `GlassSurface.tintedColor(color, tokens)`：把不透明容器色折算成能用的玻璃透明度，保留色相语义。
- 三个页面级 helper：
  - `glassPageBackground(context)` —— 玻璃开返回 `Colors.transparent`，关返回原来的 `surfaceContainerLowest`；
  - `glassOpaqueSurface(context)` —— 玻璃开返回 `tokens.solidSurface`，关返回 `scaffoldBackgroundColor`；
  - `glassSheetSurface(context)` —— 玻璃开返回透明（露出面板本身），关返回 `colorScheme.surface`。

---

## 四、改动文件（19 个）

| 文件 | 改了什么 |
| --- | --- |
| `lib/main.dart` | 启动时 `GlassSettings.initialize()`；两层 `AnimatedBuilder` 监听主题与玻璃设置；`Builder` 里注入 `GlassBackground`；`themeAnimationDuration` 取 token 里的 260ms；`_theme()` 传入 `glass:` |
| `lib/src/theme/app_theme.dart` | `AppTheme.build(colorScheme, {GlassTheme? glass})`；`scaffoldBackgroundColor` 玻璃开时透明；`extensions` 挂 `GlassTheme`；AppBar 用玻璃实色 + 发丝分割线（避免内容从标题下穿过）；InputDecoration / Card / Dialog / BottomSheet / PopupMenu / NavigationBar 的底色、圆角、描边统一换成 token |
| `lib/src/widgets/app_card.dart` | 玻璃开时改走 `GlassSurface`，并按 `variant` 取 `tintStrong` / `tintThin`；自定义 `color` 用 `tintedColor()` 折算；补一层透明 `Material` 保住默认文字样式与水波纹；玻璃关时仍走原 `Card` |
| `lib/src/widgets/floating_capsule_navigation_bar.dart` | `blurSigma` / `opacity` 改为可空，按 token 取值；玻璃时 `elevation: 0` + `StadiumBorder` 描边；新增私有 `_GlassBlur`：`sigma <= 0` 时直接返回 child（流畅档不产生离屏层） |
| `lib/src/widgets/floating_top_bar.dart` | `FloatingPillButton` 底色改 `glassOpaqueSurface` 等价色；`FloatingTitlePill` 玻璃时用 `GlassSurface`（圆角 = `barRadius`，40 高的药丸正好半高） |
| `lib/src/widgets/map_sheet_layout.dart` | 面板底色 / 阴影 / 圆角描边按玻璃设置切换（见第五节折衷说明） |
| `lib/src/widgets/public_owner_info.dart` | 不透明底色 → `glassOpaqueSurface` |
| `lib/src/widgets/trip_details/trip_via_route_map.dart` | 全屏按钮底色 → `glassOpaqueSurface` |
| `lib/src/pages/home_page.dart` | 3 处面板 handle 底色 + 空状态 `ColoredBox` → `glassSheetSurface` |
| `lib/src/pages/trip_record_details_page.dart` | 面板 handle → `glassSheetSurface`；票根卡不再强制不透明底色（让它走玻璃） |
| `lib/src/pages/search_page.dart` | 页面底 → `glassPageBackground` |
| `lib/src/pages/statistics_page.dart` | 同上 |
| `lib/src/pages/discover_page.dart` | 同上 |
| `lib/src/pages/about_page.dart` | 同上 |
| `lib/src/pages/manual_trip_page.dart` | 同上 |
| `lib/src/pages/train_trip_form_page.dart` | 同上 |
| `lib/src/pages/entity_detail_page.dart` | 同上 |
| `lib/src/pages/dashboard_unlocks_page.dart` | 整页不透明底 → `glassOpaqueSurface` |
| `lib/src/pages/settings/settings_page.dart` | 页面底 → `glassPageBackground` |
| `lib/src/pages/settings/display_settings_page.dart` | 新增「液态玻璃」设置卡：总开关、玻璃强度（轻 / 标准 / 浓）、性能档位（高 / 均衡 / 流畅）+ 中端机提示、卡片实时模糊开关 |

设置入口：**我的 → 设置 → 显示与外观 → 液态玻璃**。

---

## 五、性能策略（针对荣耀 ANY-AN00 这类中端机）

1. **真 `BackdropFilter` 只给「内容会从底下滚过去」的层**：底栏胶囊、顶栏药丸。其它一律「模拟玻璃」＝ 半透明渐变 + 1px 描边 + 外阴影，视觉几乎一致但零采样成本。
2. 卡片默认**不**做实时模糊（`cardBlur = false`），想更通透可在设置里打开；打开后模糊半径取 12（比浮层的 16 更小，因为卡片面积大）。
3. 模糊层外面套 `RepaintBoundary`，滚动时不必整屏重画。
4. 极光底用渐变而不是实时模糊，静态不重绘。
5. 三档性能：**高**（26px 模糊）/ **均衡**（16，默认）/ **流畅**（0，连 `BackdropFilter` 都不挂，代价为零）。
6. 建议：先跑「均衡」；若首页列表滚动掉帧或发热明显，切「流畅」——观感差别只有底栏胶囊从磨砂变成实心半透明。

### 折衷：地图面板不做真模糊

地图是 Android `WebView`（平台视图），`BackdropFilter` 对平台视图无效，硬上会出黑块或直接闪。所以 `MapSheetLayout` 用的是「不透明玻璃实色 + 1px 描边 + 26 圆角 + 阴影」，靠形状和描边表达玻璃感。地图退到后台或换原生地图后再考虑真模糊。

### 折衷：弹窗不做真模糊

`showDialog` 全项目 20 处，黑 scrim 下真模糊只会糊成灰块，且要改 20 个调用点。方案是在主题层统一：玻璃实色 + 1px 描边 + `dialogRadius 26`。想更「果冻」再单独给关键弹窗包 `GlassSurface`。

---

## 六、深色模式

token 明暗两套独立（深色用白色 5%~12% 的 tint、更强描边、更深阴影与底色），`GlassTheme` 由 `themeFor(brightness)` 按当前 `ColorScheme.brightness` 生成，「跟随系统 / 浅色 / 深色」三种模式都生效，切换时按 260ms 过渡。

---

## 七、数据与功能兼容性

- 没动 `models/`、`services/db_helper.dart`、`api/`；
- 没加 / 改任何数据库字段，没有迁移脚本；`SharedPreferences` 只新增 4 个外观键，与业务键不冲突；
- 覆盖安装后原有本地数据原样可读（数据库文件、表结构、目录结构都没变）；
- 关掉「液态玻璃」开关 = 完全回到 3.0.0 的原界面（所有 helper 都有非玻璃分支）。

---

## 八、构建与安装

```bash
cd app
flutter pub get

# 真机调试（推荐先这样确认观感）
flutter run --release

# 出包
flutter build apk --release
# 产物：build/app/outputs/flutter-apk/app-release.apk
# 想减小体积：
flutter build apk --release --split-per-abi
# 荣耀 ANY-AN00 装 arm64-v8a 那个即可
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

### 签名注意（很重要）

- 如果手机上的 3.0.0 是从 GitHub Releases 或 Microsoft Store 装的，签名和你本地新打的包**不一致**，覆盖安装会报 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`。
- 两条路：① 拿到原签名（`key.properties` + keystore）再出包；② 卸载重装 —— **卸载会清掉本地数据**，动手前先在应用内导出 / 云同步备份。
- 只是自己看效果的话，`flutter run` 装的是 debug 签名包，可以先卸掉旧包再 `flutter run`。

---

## 九、验证情况（如实说明）

- 本次改造在**没有 Android SDK / Gradle、也无法长期保留 Flutter SDK 的沙箱**里完成：**没有跑过 `flutter build`，没有 `dart analyze`，没有真机或模拟器截图**。所以「能不能一次编译通过」我没有验证过，不能替你打包票。
- 做过的检查：
  1. 全量 214 个 Dart 文件的括号 / 字符串 / 注释配对检查（自制脚本）通过，无误伤结构；
  2. 逐个核对用到的 `material_ui` API 是否存在：读了 `material_ui 1.11.0` 源码确认 `AppBarThemeData.shape`、`ThemeData.extension<T>()`、`Listenable` 导出、`SegmentedButton` 等；
  3. 确认 `MaterialUiCompatibilityBridge` 只插 `package:flutter/material` 的 legacy `Theme`，**不会遮掉 `material_ui` 的 `ThemeExtension`**（否则整站玻璃会静默失效）；
  4. 逻辑上逐个确认页面的 `glassPageBackground(context)` 调用点都在 `BuildContext` 作用域内。
- 第一次 `flutter run` 若报编译错误，大概率是某个 API 的细微签名差异，把报错贴出来直接改即可。

---

## 十、GPLv3 二次分发义务

这个项目原本就是 GPLv3（见 `LICENSE.txt`），你的改版是「衍生作品」，规则不变：

1. **只自己用、不分发** → 没有额外义务，怎么改都行。
2. **一旦分发**（发 APK 给朋友、上架、发到 GitHub / 网盘）→ 整个改版仍须以 **GPLv3** 授权，不能改成 MIT / 闭源。
3. 必须**提供完整对应源码**（这份 zip 就是；对外发布时建议同时提供），并且是「你实际编译的那个版本」的源码。
4. 必须**保留原作者的版权声明与 `LICENSE.txt`**，并在你修改过的文件里注明「已修改」及大致日期（本次改动集中在第三节、第四节列出的文件）。
5. **不得附加额外限制**：不能加「禁止商用」「禁止再修改」「必须署名某某」这类条款。
6. 专利授权随 GPLv3 一并给出；第 3 章反规避：不能加技术措施阻止别人修改再分发。
7. 第 6 章「用户产品」：以可安装形式分发时，要给出安装信息（对本项目就是源码 + 构建说明，别用禁止侧载的签名或 DRM 锁住）。
8. 本次新增的三个文件（`glass_tokens.dart`、`glass_settings.dart`、`glass_surface.dart`）也按 GPLv3 授权，与项目一致。

---

## 十一、想请你拍板的 6 件事

1. **玻璃强度**默认「标准」够不够？想要更「奶」可以默认「浓」。
2. **配色**：现在保留原有 8 套主题色 + 跟随系统动态取色（每套都会轻微改变极光底色）。要不要改成固定「冷白 + 淡蓝紫」，更接近 iOS 原生观感？
3. **背景**：现在是静态极光渐变（省电）。要不要做成缓慢流动（更好看，多一点 GPU）？
4. **卡片**：默认「模拟玻璃」还是默认就开真模糊？后者更通透，但列表滚动更吃 GPU。
5. **圆角**：卡片 22 / 弹窗 26，要不要再大一点（26 / 30）更「圆润」？
6. **弹窗**：现在是不透明玻璃色，要不要给关键弹窗上真模糊？

另外可选：给卡片加 iOS 那种「按下去轻微缩放到 0.98」的果冻动效（要替换 `InkWell` 为自定义手势），要不要？

---

## 十二、其余页面怎么继续按同一套主题改

1. 任何自绘底色 → 换成 `glassPageBackground(context)`；必须不透明的层用 `glassOpaqueSurface(context)`；
2. 任何卡片 → 用 `AppCard`（自动玻璃），不要手写 `Container(color: ...)`；
3. 任何弹窗 → 主题已统一，无需逐处改；要真模糊再包 `GlassSurface(borderRadius: tokens.dialogRadius)`；
4. 新增浮层 / 角标 / 状态签 → `GlassPill`；
5. 任何尺寸 / 颜色 / 时长都要从 `GlassTheme.of(context).tokens` 取，**不要在页面里写死数值**；
6. 需要第三种观感时，改 `glass_tokens.dart` 一处即可全站生效。

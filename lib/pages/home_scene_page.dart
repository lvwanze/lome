import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lome/models/user_model.dart';
import 'package:lome/pages/calendar_home_page.dart';
import 'package:lome/pages/message_board_page.dart';
import 'package:lome/pages/profile_page.dart';
import 'package:lome/pages/settings_page.dart';
import 'package:lome/pages/slow_message_home_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:lome/widgets/home_scene_background.dart';
import 'package:lome/widgets/pressable_scale.dart';
import 'package:lome/widgets/rive_campfire.dart';
import 'package:lome/widgets/rive_character.dart';
import 'package:lome/widgets/rive_snow_trail.dart';

/// 主页新场景（Figma「主页面 9」）—— 舞台：背景层 + 三个 Rive 角色
/// + 顶部入口（用户名胶囊 / 设置齿轮，复用旧主页功能）+ 底部玻璃 dock 四入口。
///
/// 设计画布 = 680 × 1491（量自效果图画框，与 Figma 导出的 1x SVG 换算系数
/// [kSvgScale] = 0.525）。所有图层用画布坐标 `Positioned`，再整体等比缩放：
/// 手机竖屏比例（宽高比 < 0.58）铺满（cover）；更宽的视口把画布加宽到视口比例
/// （背景岛面延展、前景居中锚定），整幅铺满，**两侧不留空夜色边**。
///
/// 图层自底向顶的顺序见 `docs/home-scene-spec.md`。
/// 角色命名（以 Figma 为准）：user1 = 小海豹、user2 = 黄色小鸡、汤圆 = 智能体。
class HomeScenePage extends StatelessWidget {
  const HomeScenePage({super.key});

  static const double canvasW = 680;
  static const double canvasH = 1491;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeNight,
      body: LayoutBuilder(
        builder: (context, constraints) {
          // 0.58：手机竖屏（常见 0.45~0.47）才用 680 画布 cover 裁切；
          // 更宽的视口把画布加宽到视口比例，整幅铺满、两侧不留蓝边。
          final double aspect = constraints.maxWidth / constraints.maxHeight;
          final bool portrait = aspect < 0.58;
          final double w = HomeSceneBackground.widthForAspect(aspect);
          final canvas = SizedBox(
            width: w,
            height: canvasH,
            child: const _HomeSceneCanvas(),
          );
          // Scaffold.body 给的是松约束：必须 SizedBox.expand 撑满，FittedBox 才会按
          // 视口尺寸做 cover；否则它会先把自己缩成等比内接矩形，cover 失效。
          if (portrait) {
            return ClipRect(
              child: SizedBox.expand(
                child: FittedBox(fit: BoxFit.cover, child: canvas),
              ),
            );
          }
          // 画布比例 == 视口比例：cover 即整幅铺满（无裁切、无留边）。
          return SizedBox.expand(
            child: FittedBox(fit: BoxFit.cover, child: canvas),
          );
        },
      ),
    );
  }
}

class _HomeSceneCanvas extends StatefulWidget {
  const _HomeSceneCanvas();

  @override
  State<_HomeSceneCanvas> createState() => _HomeSceneCanvasState();
}

class _HomeSceneCanvasState extends State<_HomeSceneCanvas> {
  /// SVG 原始尺寸 → 画布坐标的缩放系数（导出为 1x，效果图画框是它的 0.525 倍）。
  static const double _k = 0.525;

  // ── 顶部栏（画布坐标，量自效果图）────────────────────────────────────
  static const double _pillLeft = 49;
  static const double _pillTop = 61;
  static const double _pillWidth = 291;
  static const double _pillHeight = 95;
  static const double _avatarSize = 67;

  // 齿轮 PNG 是 500×500，图形本体只占 405×400（四周留透明边），
  // 按比例放大到 92.6 显示，让图形本体落在效果图的 75×74 位置 (541, 73)。
  static const double _gearBox = 92.6;
  static const double _gearLeft = 541 - 47 * (_gearBox / 500);
  static const double _gearTop = 73 - 50 * (_gearBox / 500);

  // ── 角色（Rive，画布坐标）────────────────────────────────────────────
  // 三个 .riv 的画板尺寸 = 原静态 SVG 的视口（user2 377×394、小海豹 500×500、
  // 汤圆 187×118）。RiveCharacter 在自己 size×size 的方框里 fit.contain 居中
  // 画板，所以方框边长 = 画板长边 × 缩放，左上角 = 槽位左上角 − 居中留白。
  //
  // user2：原槽位 (190,717)，画板宽 377×_k 比方框窄 17×_k → 水平留白一半。
  static const double _user2Left = 190 - (394 - 377) * _k / 2; // 185.5375
  static const double _user2Top = 717;
  static const double _user2Size = 394 * _k; // 206.85
  //
  // 汤圆：原槽位 (530,767)，画板高 118×_k 比方框矮 69×_k → 垂直留白一半。
  static const double _tangyuanLeft = 530;
  static const double _tangyuanTop = 767 - (187 - 118) * _k / 2; // 748.8875
  static const double _tangyuanSize = 187 * _k; // 98.175
  //
  // 小海豹：avatar.riv 画板 500×500（旧导出，造型与 user1.svg 略异），按「可见
  // 内容高度」对齐旧槽位并中心对齐：旧 SVG 内容盒（svg px 78..297 × 60..355 →
  // 画布中心 (450.4375, 831.9375)、高 295×_k = 154.875）↔ 画板内容盒（px
  // 134..444 × 78..482，中心 (289, 280)、高 404）。t = 154.875 / 404 = 0.383354。
  static const double _user1Scale = 0.383354;
  static const double _user1Size = 500 * _user1Scale; // 191.677
  static const double _user1Left = 450.4375 - 289 * _user1Scale; // 339.6482
  static const double _user1Top = 831.9375 - 280 * _user1Scale; // 724.5984

  // 热区：RiveCharacter 的方框含大片透明留白且相邻方框有重叠（user2 ∩ 小海豹
  // 约 53 画布单位宽），用可见轮廓的包围盒椭圆收口（各边放大 4%），三个椭圆
  // 互不相交，点空白处不会误触角色，也不会被相邻角色的方框抢走。
  static const _HitEllipse _user2Hit = _HitEllipse(
    center: Offset(290.80, 824.36),
    rx: 60.06,
    ry: 82.17,
  );
  static const _HitEllipse _user1Hit = _HitEllipse(
    center: Offset(450.44, 831.94),
    rx: 61.80,
    ry: 80.53,
  );
  static const _HitEllipse _tangyuanHit = _HitEllipse(
    center: Offset(579.09, 798.24),
    rx: 48.32,
    ry: 28.12,
  );

  // ── 左侧白云（Flutter 慢飘，画布坐标）─────────────────────────────────
  // cloud.svg 视口 216×145（单 path 白色 80%）。按效果图拟合缩放 1.2×（相对 _k）
  // → 136.08×91.35，左上角 (−10, 624.2)：左缘被画布裁掉一小截，与效果图一致。
  static const double _cloudLeft = -10;
  static const double _cloudTop = 624.2;
  static const double _cloudWidth = 216 * _k * 1.2; // 136.08
  static const double _cloudHeight = 145 * _k * 1.2; // 91.35

  // ── 篝火（Rive，画布坐标）────────────────────────────────────────────
  // 火堆 (2).svg 画板 480×480 → 槽位 480×_k = 252；左上角量自效果图 (348.6, 894.6)。
  static const double _fireLeft = 348.6;
  static const double _fireTop = 894.6;
  static const double _fireSize = 480 * _k; // 252
  // 热区：可见轮廓包围盒（画布 x 381.7–566.5、y 971.3–1122.5）的椭圆放大 5%，
  // 和小海豹热区（底 912.5）留 55 画布单位空隙；透明方框其余部分不抢点击。
  static const _HitEllipse _fireHit = _HitEllipse(
    center: Offset(474.1, 1046.85),
    rx: 97.0,
    ry: 79.4,
  );

  // ── 底部 dock（画布坐标）────────────────────────────────────────────
  static const double _dockLeft = 42.5;
  static const double _dockTop = 1348.5;
  static const double _dockWidth = 582;
  static const double _dockHeight = 105;
  static const double _navIconSize = 128 * _k; // 67.2
  // 触控热区放大到 84×84（手机竖屏约 48 逻辑像素），视觉图标仍为 67.2 居中。
  static const double _navHitSize = 84;

  User? _user;

  /// 宽视口下画布加宽后，前景（角色/篝火/dock/顶栏）相对 680 基准的居中偏移。
  /// 云与松树贴左，不随偏移。
  double _dx = 0;

  /// 篝火状态句柄：角色被 pet 时调 `cheer()` 让火苗呼应。
  final GlobalKey<RiveCampfireState> _fireKey = GlobalKey<RiveCampfireState>();

  /// 跟手走动留在雪坡上的浅蓝足迹。
  final SnowTrailController _snowTrail = SnowTrailController();

  @override
  void dispose() {
    _snowTrail.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final user = await AuthService().getUserInfo();
      if (!mounted) return;
      setState(() => _user = user);
    } catch (_) {
      // 未登录 / 演示环境拿不到用户信息时保留 USERNAME 占位。
    }
  }

  void _push(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _dx = (constraints.maxWidth - HomeScenePage.canvasW) / 2;
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // 1–5. 背景层（深夜空底 / 三颗星 / 远景山体 / 小岛 / 前后两棵松树），
            //      与所有功能页共用 `HomeSceneBackground`；画布同比例，FittedBox 缩放系数为 1。
            const Positioned.fill(child: HomeSceneBackground()),
            // 6. 左侧白云：Flutter 侧慢飘（SVG 单 path，flutter_svg 直接画，不占 Rive）。
            const Positioned(
              left: _cloudLeft,
              top: _cloudTop,
              width: _cloudWidth,
              height: _cloudHeight,
              child: _DriftingCloud(),
            ),
            // 7. 篝火（Rive，assets/rive/fire.riv）：常燃火苗摇曳；点按切换熄灭/点燃
            //    （熄灭有烟团上升）；角色被 pet 时火苗 cheer 呼应（见 _character）。
            Positioned(
              left: _fireLeft + _dx,
              top: _fireTop,
              width: _fireSize,
              height: _fireSize,
              child: RiveCampfire(
                key: _fireKey,
                assetPath: 'assets/rive/fire.riv',
                artboard: 'Artboard 1',
                stateMachine: 'State Machine 1',
                size: _fireSize,
                // 组件方框局部坐标 + (left, top) 即画布坐标，与角色同一套热区收口。
                hitTest:
                    (local, _) => _fireHit.contains(
                      local + const Offset(_fireLeft, _fireTop),
                    ),
              ),
            ),
            // 8. 雪地浅蓝足迹：跟手走动的角色把脚印留在雪坡上、慢慢融化，垫在角色脚下。
            Positioned(
              left: _dx,
              top: 0,
              width: HomeScenePage.canvasW,
              height: HomeScenePage.canvasH,
              child: IgnorePointer(child: SnowTrail(controller: _snowTrail)),
            ),
            // 9. 角色（命名以 Figma 为准，见 docs/home-scene-spec.md）：
            //    user1 = 小海豹、user2 = 黄色小鸡、汤圆 = 智能体（白色圆团）。
            //    接 Rive（assets/rive/*.riv）：点按 pet、按住 isHeld、拖动 drag。
            _character(
              assetPath: 'assets/rive/user2.riv',
              label: 'user2 黄色小鸡',
              left: _user2Left,
              top: _user2Top,
              size: _user2Size,
              hit: _user2Hit,
              onWalkOffsetChanged:
                  (off) => _snowTrail.step(
                    Offset(
                          _user2Left + _user2Size * 0.505,
                          _user2Top + _user2Size * 0.896,
                        ) +
                        off,
                    trackId: 'user2',
                  ),
            ),
            _character(
              assetPath: 'assets/rive/avatar.riv',
              label: 'user1 小海豹',
              left: _user1Left,
              top: _user1Top,
              size: _user1Size,
              hit: _user1Hit,
              onWalkOffsetChanged:
                  (off) => _snowTrail.step(
                    Offset(
                          _user1Left + _user1Size * 0.575,
                          _user1Top + _user1Size * 0.962,
                        ) +
                        off,
                    trackId: 'user1',
                  ),
            ),
            _character(
              assetPath: 'assets/rive/tangyuan.riv',
              label: '汤圆 智能体',
              left: _tangyuanLeft,
              top: _tangyuanTop,
              size: _tangyuanSize,
              hit: _tangyuanHit,
            ),
            // 9. 底部玻璃 dock（背板 + 四个主功能入口）
            _buildDock(),
            // 10. 顶部栏：左上用户名胶囊 → 个人页，右上齿轮 → 设置页（复用旧主页入口）
            _buildUserPill(),
            _buildSettingsGear(),
          ],
        );
      },
    );
  }

  Widget _character({
    required String assetPath,
    required String label,
    required double left,
    required double top,
    required double size,
    required _HitEllipse hit,
    void Function(Offset walkOffset)? onWalkOffsetChanged,
  }) {
    return Positioned(
      left: left + _dx,
      top: top,
      width: size,
      height: size,
      child: Semantics(
        label: label,
        button: true,
        child: RiveCharacter(
          assetPath: assetPath,
          artboard: 'Artboard 1',
          stateMachine: 'State Machine 1',
          size: size,
          onWalkOffsetChanged: onWalkOffsetChanged,
          // RiveCharacter 方框是画布里的画板外接正方形，局部坐标 + (left, top)
          // 即画布坐标，直接拿去和画布坐标下的热区椭圆比对。
          hitTest: (local, _) => hit.contains(local + Offset(left, top)),
          // 被摸（pet）时让篝火呼应：火苗上窜回弹一次（熄灭时 cheer 无视觉变化）。
          onInput: (input, _) {
            if (input == CharacterInput.pet) _fireKey.currentState?.cheer();
          },
        ),
      ),
    );
  }

  Widget _buildDock() {
    return Positioned(
      left: _dockLeft + _dx,
      top: _dockTop,
      width: _dockWidth,
      height: _dockHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 玻璃卡背板：数值取自 导航栏背景.svg（1100×200 rx100 → 577.5×105 r52.5，
          // #E6E6E6 20% 填充 + #AFC5AE 50% 下投影 dy 4.2 σ1.05，另有 1px 亮边）。
          // 该 SVG 的投影写在 <filter> 里，flutter_svg 不渲染 filter，故用 Flutter 装饰还原。
          Positioned.fill(
            child: IgnorePointer(
              child: _FrostedPanel(
                borderRadius: BorderRadius.circular(_dockHeight / 2),
                color: const Color(0xFFE6E6E6).withValues(alpha: 0.2),
                borderColor: Colors.white.withValues(alpha: 0.30),
                blurSigma: 8,
                boxShadows: [
                  BoxShadow(
                    color: const Color(0xFFAFC5AE).withValues(alpha: 0.5),
                    offset: const Offset(0, 4.2),
                    blurRadius: 1.5,
                  ),
                ],
              ),
            ),
          ),
          // 图标位置量自效果图左上角（128×128 SVG × 0.525 = 67.2）。
          _navItem(
            asset: 'assets/scene/home/nav_calendar.svg',
            label: '日历',
            left: 103,
            top: 1368,
            onTap: () => _push(const CalendarPage()),
          ),
          _navItem(
            asset: 'assets/scene/home/nav_message_board.svg',
            label: '留言板',
            left: 239,
            top: 1368,
            onTap: () => _push(const MessageBoardPage()),
          ),
          _navItem(
            asset: 'assets/scene/home/nav_slow_letter.svg',
            label: '慢信',
            left: 375,
            top: 1368,
            onTap: () => _push(const SlowMessageHomePage()),
          ),
          _navItem(
            asset: 'assets/scene/home/nav_coread.svg',
            label: '共读',
            left: 504,
            top: 1366,
            onTap: () => AppToast.info(context, '共读开发中'),
          ),
        ],
      ),
    );
  }

  Widget _navItem({
    required String asset,
    required String label,
    required double left,
    required double top,
    required VoidCallback onTap,
  }) {
    final double pad = (_navHitSize - _navIconSize) / 2;
    return Positioned(
      left: left - _dockLeft - pad,
      top: top - _dockTop - pad,
      width: _navHitSize,
      height: _navHitSize,
      child: Semantics(
        button: true,
        label: label,
        child: PressableScale(
          pressedScale: 0.86,
          haptic: true,
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(pad),
            child: SvgPicture.asset(asset, fit: BoxFit.fill),
          ),
        ),
      ),
    );
  }

  Widget _buildUserPill() {
    return Positioned(
      left: _pillLeft + _dx,
      top: _pillTop,
      width: _pillWidth,
      height: _pillHeight,
      child: Semantics(
        button: true,
        label: '个人资料',
        child: PressableScale(
          pressedScale: 0.96,
          haptic: true,
          onTap: () => _push(ProfilePage(isBound: _user?.isBound ?? false)),
          child: _FrostedPanel(
            borderRadius: BorderRadius.circular(_pillHeight / 2),
            color: Colors.white.withValues(alpha: 0.18),
            borderColor: Colors.white.withValues(alpha: 0.12),
            blurSigma: 8,
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 20),
              child: Row(
                children: [
                  Container(
                    width: _avatarSize,
                    height: _avatarSize,
                    decoration: const BoxDecoration(
                      color: Color(0xFFD9D9D9),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _user?.nickname ?? 'USERNAME',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w400,
                          color: Colors.white,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsGear() {
    return Positioned(
      left: _gearLeft + _dx,
      top: _gearTop,
      width: _gearBox,
      height: _gearBox,
      child: Semantics(
        button: true,
        label: '设置',
        child: PressableScale(
          pressedScale: 0.88,
          haptic: true,
          onTap: () => _push(const SettingsPage()),
          child: Image.asset(
            'assets/images/settings_icon.png',
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}

/// 角色热区椭圆（画布坐标）：只罩住角色可见轮廓，避免透明留白抢走点击。
class _HitEllipse {
  const _HitEllipse({required this.center, required this.rx, required this.ry});

  final Offset center;
  final double rx;
  final double ry;

  bool contains(Offset p) {
    final dx = (p.dx - center.dx) / rx;
    final dy = (p.dy - center.dy) / ry;
    return dx * dx + dy * dy <= 1;
  }
}

/// 左侧白云：Flutter 侧慢飘——水平 ±6、垂直 ±1.8 画布单位的正弦漂移，
/// 周期 12s，整体像挂在左树梢上方缓缓挪动（左缘始终被画布裁掉一小截）。
///
/// cloud.svg 是单 path 白 80%，无 mask/filter，flutter_svg 直接画；
/// `RepaintBoundary` 把 SVG 光栅化一次，每帧只挪图层，避免逐帧重绘矢量。
class _DriftingCloud extends StatefulWidget {
  const _DriftingCloud();

  @override
  State<_DriftingCloud> createState() => _DriftingCloudState();
}

class _DriftingCloudState extends State<_DriftingCloud>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        child: RepaintBoundary(
          child: SvgPicture.asset(
            'assets/scene/home/cloud.svg',
            fit: BoxFit.fill,
          ),
        ),
        builder: (context, child) {
          final double t = _ctrl.value * 2 * math.pi;
          return Transform.translate(
            offset: Offset(6 * math.sin(t), 1.8 * math.sin(t + 1.1)),
            child: child,
          );
        },
      ),
    );
  }
}

/// 新场景 UI 的静态玻璃底：半透明填色 + 1px 亮边 + 投影。
///
/// 移动端叠加真实背板模糊；Web 端沿用 `GlassSurface` 的约定跳过
/// `BackdropFilter`（CanvasKit 上每帧读屏做高斯模糊会把帧率拖垮），
/// 只保留静态霜面观感。
class _FrostedPanel extends StatelessWidget {
  const _FrostedPanel({
    required this.borderRadius,
    required this.color,
    this.borderColor,
    this.boxShadows = const [],
    this.blurSigma = 8,
    this.child,
  });

  final BorderRadius borderRadius;
  final Color color;
  final Color? borderColor;
  final List<BoxShadow> boxShadows;
  final double blurSigma;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final Widget glass = ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!kIsWeb)
            BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: const SizedBox.expand(),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: borderRadius,
              border:
                  borderColor == null
                      ? null
                      : Border.all(color: borderColor!, width: 1),
            ),
          ),
        ],
      ),
    );

    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        if (boxShadows.isNotEmpty)
          Positioned.fill(
            child: CustomPaint(
              painter: _OuterShadowPainter(
                borderRadius: borderRadius,
                shadows: boxShadows,
              ),
            ),
          ),
        Positioned.fill(child: glass),
        if (child != null) child!,
      ],
    );
  }
}

/// 只画在圆角形状**外侧**的投影。
///
/// 对应 SVG 里 `feComposite operator="out"` 的 drop-shadow：阴影被形状挖空，
/// 不会从半透明玻璃底后面透出来（Flutter 自带的 `BoxShadow` 做不到，会把
/// 20% 透明度的玻璃底染成阴影色）。
class _OuterShadowPainter extends CustomPainter {
  const _OuterShadowPainter({
    required this.borderRadius,
    required this.shadows,
  });

  final BorderRadius borderRadius;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final RRect rrect = borderRadius.toRRect(rect);
    final double spread = shadows.fold<double>(
      0,
      (m, s) => m + s.blurRadius + s.offset.distance,
    );
    canvas.saveLayer(rect.inflate(spread + 4), Paint());
    for (final BoxShadow shadow in shadows) {
      // 与 BoxShadow 相同的模糊换算：sigma = blurRadius × 0.57735 + 0.5。
      final double sigma = shadow.blurRadius * 0.57735 + 0.5;
      canvas.drawRRect(
        rrect.shift(shadow.offset),
        Paint()
          ..color = shadow.color
          ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, sigma),
      );
    }
    // 把形状内部挖空：阴影只留在圆角矩形外侧（CanvasKit 下 Path.combine +
    // clipPath 实测没挖掉内部，saveLayer + clear 才可靠）。
    canvas.drawRRect(rrect, Paint()..blendMode = ui.BlendMode.clear);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OuterShadowPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.shadows != shadows;
}

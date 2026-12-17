import 'package:flutter/material.dart';
import 'package:lome/pages/home_scene_page.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 绑定成功页。
///
/// 变更点（对应 OWNERS 第 5 条）：
/// 1. 文案统一为「绑定成功」，不再出现「成为情侣 / 成为伴侣」；
/// 2. 去掉 emoji 彩条符号，改为光环扩散 + 对勾描边 + 文案上浮的进场动画；
/// 3. 双方都从这一页进入首页，进入时把绑定日期写入本地（幂等），
///    日历页与周报页的「在一起第 N 天」由此不再归零。
class BindSuccessPage extends StatefulWidget {
  final String partnerNickname;

  const BindSuccessPage({super.key, required this.partnerNickname});

  @override
  State<BindSuccessPage> createState() => _BindSuccessPageState();
}

class _BindSuccessPageState extends State<BindSuccessPage>
    with SingleTickerProviderStateMixin {
  static const String _kBindDate = 'bind_date';
  static const String _kPartnerName = 'partner_name';

  late final AnimationController _controller;
  bool _isLeaving = false;
  DateTime? _bindDate;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppMotion.slow * 2)
      ..forward();
    _recordBinding();
  }

  Future<void> _recordBinding() async {
    final prefs = await SharedPreferences.getInstance();
    // 已记录过就不覆盖，避免重复进入本页把绑定日期推后。
    var raw = prefs.getString(_kBindDate);
    if (raw == null) {
      raw = DateTime.now().toIso8601String();
      await prefs.setString(_kBindDate, raw);
    }
    await prefs.setString(_kPartnerName, widget.partnerNickname);
    final parsed = DateTime.tryParse(raw);
    if (!mounted) return;
    setState(() => _bindDate = parsed);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _dayText {
    final date = _bindDate;
    if (date == null) return '今天开始记录你们的日子';
    final days = DateTime.now().difference(date).inDays + 1;
    return '${date.year}年${date.month}月${date.day}日 · 第 $days 天';
  }

  double _p(double start, double end) {
    final value = _controller.value;
    if (value <= start) return 0;
    if (value >= end) return 1;
    return (value - start) / (end - start);
  }

  Widget _fadeUp({
    required double start,
    required double end,
    required Widget child,
  }) {
    final t = AppMotion.standard.transform(_p(start, end));
    return Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: child),
    );
  }

  /// 清掉绑定链路上留下的引导页 / 个人信息页，回到首页后只有一层栈，
  /// 不会出现「返回要按两次」。
  void _enterHome() {
    if (_isLeaving) return;
    setState(() => _isLeaving = true);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScenePage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/welcome_bg_3.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _controller,
            builder:
                (context, _) => SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTextStyles.spacingXL,
                    vertical: AppTextStyles.spacingXL,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: AppTextStyles.spacingXL),
                      _badge(),
                      const SizedBox(height: AppTextStyles.spacingL),
                      _fadeUp(
                        start: 0.42,
                        end: 0.72,
                        child: Text(
                          '绑定成功',
                          style: AppTextStyles.title.copyWith(fontSize: 30),
                        ),
                      ),
                      const SizedBox(height: AppTextStyles.spacingS),
                      _fadeUp(
                        start: 0.52,
                        end: 0.82,
                        child: Text(
                          '你和 ${widget.partnerNickname} 的专属空间已经开启',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTextStyles.spacingS),
                      _fadeUp(
                        start: 0.60,
                        end: 0.90,
                        child: Text(
                          _dayText,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTextStyles.spacingXL),
                      _fadeUp(
                        start: 0.68,
                        end: 1.0,
                        child: AppButton(
                          label: '开始旅程',
                          icon: Icons.arrow_forward_rounded,
                          expand: true,
                          onPressed: _isLeaving ? null : _enterHome,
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

  /// 对勾徽章：两层光环向外扩散，中心圆弹入，对勾随进度描边。
  Widget _badge() {
    const diameter = 132.0;
    final pop = AppMotion.emphasized.transform(_p(0.0, 0.38));
    final ringOne = _p(0.10, 0.70);
    final ringTwo = _p(0.26, 0.86);
    final check = AppMotion.standard.transform(_p(0.30, 0.78));

    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _ring(ringOne, diameter, 0.45),
          _ring(ringTwo, diameter, 0.28),
          Transform.scale(
            scale: 0.6 + 0.4 * pop,
            child: Container(
              width: diameter * 0.66,
              height: diameter * 0.66,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primary, width: 2),
                boxShadow: const [
                  BoxShadow(color: AppColors.shadow, blurRadius: 12),
                ],
              ),
              child: CustomPaint(
                painter: _CheckPainter(
                  progress: check,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ring(double t, double diameter, double maxSpread) {
    if (t <= 0 || t >= 1) return const SizedBox.shrink();
    return Opacity(
      opacity: (1 - t).clamp(0.0, 1.0),
      child: Container(
        width: diameter * (0.66 + maxSpread * t),
        height: diameter * (0.66 + maxSpread * t),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }
}

/// 按进度描出对勾，避免整页 Lottie 依赖。
class _CheckPainter extends CustomPainter {
  const _CheckPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final path =
        Path()
          ..moveTo(size.width * 0.28, size.height * 0.52)
          ..lineTo(size.width * 0.44, size.height * 0.68)
          ..lineTo(size.width * 0.74, size.height * 0.34);

    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * 0.055
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;

    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * progress), paint);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

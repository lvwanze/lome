import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// 雪地上的一枚浅蓝脚印。
class SnowFootprint {
  const SnowFootprint({
    required this.position,
    required this.angle,
    required this.born,
  });

  final Offset position;

  /// 行进方向（弧度，0 = 向右）。
  final double angle;

  /// 生成时刻（相对轨迹时钟的秒数）。
  final double born;
}

/// 雪地足迹数据：按角色脚下位置累计行进距离，每隔 [stepGap] 落一枚左右交替的脚印，
/// 超过 [life] 秒的脚印自动融化消失。
class SnowTrailController extends ChangeNotifier {
  static const double stepGap = 34;

  /// 脚印完全消散所需秒数。
  static const double life = 11;

  final List<SnowFootprint> prints = <SnowFootprint>[];

  double _now = 0;

  /// 每个角色各自独立的落印参考点（按 trackId 区分），避免多人同时走动互相连线。
  final Map<Object, Offset> _lastGrounds = <Object, Offset>{};
  final Map<Object, bool> _leftToggles = <Object, bool>{};

  double get now => _now;

  /// 由视图 Ticker 驱动时间推进与过期清理。
  void advanceTo(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1e6;
    final before = prints.length;
    prints.removeWhere((p) => _now - p.born > life);
    // 场上有脚印期间持续刷新，保证 6.5s~11s 的淡出过程逐帧平滑过渡。
    if (prints.isNotEmpty || before != prints.length) notifyListeners();
  }

  /// 角色跟手移动时传入当前脚底落点（画布坐标）。停下不动不会重复落印。
  /// [trackId] 标识角色来源（如 user1 / user2），不传时归入默认轨迹。
  void step(Offset groundPos, {Object? trackId}) {
    final key = trackId ?? 0;
    final last = _lastGrounds[key];
    if (last == null) {
      _lastGrounds[key] = groundPos;
      return;
    }
    final delta = groundPos - last;
    final dist = delta.distance;
    if (dist < stepGap) return;

    final dir = delta / dist;
    final heading = math.atan2(dir.dy, dir.dx);
    final perp = Offset(-dir.dy, dir.dx);
    final before = prints.length;
    var covered = 0.0;
    var next = stepGap * 0.5;
    var leftToggle = _leftToggles[key] ?? true;
    while (covered + next <= dist) {
      covered += next;
      next = stepGap;
      final center = last + dir * covered;
      final side = (leftToggle = !leftToggle) ? 1.0 : -1.0;
      prints.add(
        SnowFootprint(
          position: center + perp * (5.2 * side),
          angle: heading + (side < 0 ? -0.1 : 0.1),
          born: _now,
        ),
      );
    }
    // 保留未凑满一步的余量，保证连续小步移动时步距均匀。
    _lastGrounds[key] = last + dir * covered;
    _leftToggles[key] = leftToggle;
    if (prints.length != before) notifyListeners();
  }

  /// 抬起手/角色停稳后重置参考点，避免下一次起步把原地一段折线补满脚印。
  void resetAnchor({Object? trackId}) {
    if (trackId == null) {
      _lastGrounds.clear();
    } else {
      _lastGrounds.remove(trackId);
    }
  }

  void clear() {
    if (prints.isEmpty) return;
    prints.clear();
    _lastGrounds.clear();
    notifyListeners();
  }
}

/// 直接叠在雪地小岛之上、角色脚下层的浅蓝足迹绘制组件（不响应点击）。
class SnowTrail extends StatefulWidget {
  const SnowTrail({super.key, required this.controller});

  final SnowTrailController controller;

  @override
  State<SnowTrail> createState() => _SnowTrailState();
}

class _SnowTrailState extends State<SnowTrail>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    widget.controller.advanceTo(elapsed);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          return CustomPaint(
            painter: SnowTrailPainter(
              prints: widget.controller.prints,
              now: widget.controller.now,
            ),
          );
        },
      ),
    );
  }
}

class SnowTrailPainter extends CustomPainter {
  SnowTrailPainter({required this.prints, required this.now});

  final List<SnowFootprint> prints;
  final double now;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in prints) {
      final age = now - p.born;
      if (age > SnowTrailController.life) continue;
      final fadeIn = (age / 0.22).clamp(0.0, 1.0);
      final fadeOut =
          age < 6.5
              ? 1.0
              : (1.0 - (age - 6.5) / (SnowTrailController.life - 6.5)).clamp(
                0.0,
                1.0,
              );
      final opacity = fadeIn * fadeOut;
      if (opacity <= 0.01) continue;

      canvas.save();
      canvas.translate(p.position.dx, p.position.dy);
      // 脚底朝向角转成椭圆长轴（原本竖放的长椭圆）旋转角。
      canvas.rotate(p.angle + math.pi / 2);

      // 压雪凹槽外圈（浅蓝阴影）+ 内侧亮雪反光边。
      final outer =
          Paint()
            ..color = const Color(0xFF8EB2E0).withValues(alpha: 0.34 * opacity);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 8, height: 12.4),
        outer,
      );
      final inner =
          Paint()
            ..color = const Color(0xFFA8C8EE).withValues(alpha: 0.46 * opacity);
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(0.3, 0.6),
          width: 5.8,
          height: 9.4,
        ),
        inner,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(SnowTrailPainter oldDelegate) =>
      oldDelegate.prints != prints || oldDelegate.now != now;
}

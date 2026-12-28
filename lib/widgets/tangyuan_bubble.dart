import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/glass_surface.dart';
import 'package:lome/widgets/pressable_scale.dart';

// C1 调参区。待机球本身就是胶囊收起的形态，展开后没有头像占位。
const _diameter = 56.0;
const _minimumSpeechWidth = _diameter * 1.75;
const _widthLimit = 320.0;
const _screenFraction = .78;
const _padding = EdgeInsets.symmetric(horizontal: 22, vertical: 10);
const _multiRadius = 22.0;
const _footnoteGap = 6.0;
const _answerLines = 2;
const _rise = 8.0;
const _breathPeriod = Duration(milliseconds: 3400);
const _breathScale = .025;
const _glintTravel = 2.0;
const _sweepPeriod = Duration(milliseconds: 1400);
const _bubblePress = .96;

const _frostBlur = 14.0;
const _veil = .36;
const _tint = .18;
const _rimWidth = 1.5;
const _rimStrength = .55;
const _tipHeight = 7.0;

const _userVeil = .24;
const _userTint = .55;
const _userPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
const _userHeight = 44.0;
const _userMultiRadius = 20.0;

const _inputHeight = 48.0;
const _inputPadding = EdgeInsets.only(left: 18, right: 7);
const _sendGap = 10.0;
const _sendDiameter = 34.0;
const _sendIcon = 20.0;
const _sendPress = .92;
const _inputLimit = 2000;

enum TangyuanBubbleStatus { idle, thinking, answered, failed }

double _maxWidth(BuildContext context, double? override) =>
    override ??
    math.min(_widthLimit, MediaQuery.sizeOf(context).width * _screenFraction);

/// 轮廓按最终文字一次排版，不让动画中的中间宽度反复改变换行位置。
({Size size, bool multi}) _measure(
  BuildContext context,
  String text,
  TextStyle style,
  double limit, {
  bool user = false,
}) {
  if (!user && text.isEmpty) {
    return (size: const Size.square(_diameter), multi: false);
  }
  final padding = user ? _userPadding : _padding;
  final available = math.max(0.0, limit - padding.horizontal);
  final inherited = DefaultTextStyle.of(context).style.merge(style);
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style:
          MediaQuery.boldTextOf(context)
              ? inherited.copyWith(fontWeight: FontWeight.bold)
              : inherited,
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: user ? null : _answerLines,
    ellipsis: user ? null : '…',
  )..layout(maxWidth: available);
  final multi = painter.computeLineMetrics().length > 1;
  final minWidth = user ? _userHeight : _minimumSpeechWidth;
  final width = math.min(
    limit,
    math.max(minWidth, painter.width.ceilToDouble() + padding.horizontal),
  );
  final height = math.max(
    user ? _userHeight : _diameter,
    painter.height + padding.vertical,
  );
  painter.dispose();
  return (size: Size(width, height), multi: multi);
}

/// 由调用方控制状态。只有 answered 需要提供正文，组件本身不请求数据。
class TangyuanBubble extends StatefulWidget {
  const TangyuanBubble({
    super.key,
    required this.status,
    this.text = '',
    this.onTap,
    this.showFootnote = true,
    this.maxWidth,
  }) : assert(status != TangyuanBubbleStatus.answered || text != ''),
       assert(maxWidth == null || maxWidth >= _diameter);

  final TangyuanBubbleStatus status;
  final String text;
  final VoidCallback? onTap;
  final bool showFootnote;
  final double? maxWidth;

  @override
  State<TangyuanBubble> createState() => _TangyuanBubbleState();
}

class _TangyuanBubbleState extends State<TangyuanBubble> {
  // 思考时移除手势，保留同一个球的尺寸与光照相位。
  final _capsuleKey = GlobalKey();
  Timer? _tapGuard;
  bool _entering = false;

  @override
  void initState() {
    super.initState();
    if (widget.status == TangyuanBubbleStatus.answered) {
      _entering = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _entering = false);
      });
    }
  }

  void _tap() {
    if (_tapGuard != null || widget.status == TangyuanBubbleStatus.thinking) {
      return;
    }
    _tapGuard = Timer(AppMotion.slow, () => _tapGuard = null);
    widget.onTap?.call();
  }

  @override
  void dispose() {
    _tapGuard?.cancel();
    super.dispose();
  }

  String get _message => switch (widget.status) {
    TangyuanBubbleStatus.idle => '',
    TangyuanBubbleStatus.thinking =>
      widget.text.isEmpty ? '汤圆正在想…' : widget.text,
    TangyuanBubbleStatus.answered => widget.text,
    TangyuanBubbleStatus.failed =>
      widget.text.isEmpty ? '汤圆没听清，再点一次' : widget.text,
  };

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final idle = widget.status == TangyuanBubbleStatus.idle;
    final thinking = widget.status == TangyuanBubbleStatus.thinking;
    final answered = widget.status == TangyuanBubbleStatus.answered;
    final text = _entering && answered && !reduced ? '' : _message;
    final style = AppTextStyles.body.copyWith(
      color: answered ? AppColors.textPrimary : AppColors.textSecondary,
    );

    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: _maxWidth(context, widget.maxWidth),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final target = _measure(context, text, style, constraints.maxWidth);
            final sizer = SizedBox.fromSize(size: target.size);
            final bubble = _PearlMotion(
              key: _capsuleKey,
              breathing: idle && !reduced,
              moving: (thinking || idle) && !reduced,
              builder:
                  (phase) => _surface(
                    radius: target.multi ? _multiRadius : _diameter / 2,
                    phase: phase,
                    sweep: thinking && !reduced,
                    size:
                        reduced
                            ? sizer
                            : AnimatedSize(
                              alignment: Alignment.centerLeft,
                              duration: AppMotion.medium,
                              curve: AppMotion.standard,
                              child: sizer,
                            ),
                    child: _Wording(
                      text: text,
                      style: style,
                      reduced: reduced,
                      lineWidth: math.max(
                        0,
                        target.size.width - _padding.horizontal,
                      ),
                    ),
                  ),
            );
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!thinking && widget.onTap != null)
                  Semantics(
                    button: true,
                    label: idle ? '召唤汤圆' : null,
                    child: PressableScale(
                      pressedScale: _bubblePress,
                      spring: AppMotion.pressSpring,
                      onTap: _tap,
                      child: bubble,
                    ),
                  )
                else
                  bubble,
                if (answered && widget.showFootnote && text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: _footnoteGap),
                    child: Text('AI 生成，仅供参考', style: AppTextStyles.caption),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Wording extends StatelessWidget {
  const _Wording({
    required this.text,
    required this.style,
    required this.reduced,
    required this.lineWidth,
  });
  final String text;
  final TextStyle style;
  final bool reduced;
  final double lineWidth;

  // 保留最终的换行，收拢时整段文字随轮廓缩小，避免两端被截断。
  static final _total = AppMotion.fast + AppMotion.base;
  static final _inCurve = Interval(
    AppMotion.fast.inMicroseconds / _total.inMicroseconds,
    1,
    curve: AppMotion.standard,
  );

  @override
  Widget build(BuildContext context) {
    final content =
        text.isEmpty
            ? null
            : Padding(
              key: ValueKey(text),
              padding: _padding,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: lineWidth,
                  child: Text(
                    text,
                    style: style,
                    textAlign: TextAlign.center,
                    maxLines: _answerLines,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            );
    if (reduced) return content ?? const SizedBox.shrink();
    return AnimatedSwitcher(
      duration: _total,
      reverseDuration: AppMotion.fast,
      switchInCurve: _inCurve,
      transitionBuilder: _transition,
      child: content,
    );
  }

  static Widget _transition(Widget child, Animation<double> animation) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final leaving = animation.status == AnimationStatus.reverse;
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, leaving ? 0 : _rise * (1 - animation.value)),
            child: child,
          ),
        );
      },
    );
  }
}

/// 用户发出的消息，右对齐，始终静止。
class UserMessageBubble extends StatelessWidget {
  const UserMessageBubble({super.key, required this.text, this.maxWidth})
    : assert(maxWidth == null || maxWidth > 0);

  final String text;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.body.copyWith(color: AppColors.textPrimary);
    return Align(
      alignment: Alignment.centerRight,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: _maxWidth(context, maxWidth)),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final target = _measure(
              context,
              text,
              style,
              constraints.maxWidth,
              user: true,
            );
            return _surface(
              kind: _Kind.user,
              radius: target.multi ? _userMultiRadius : _userHeight / 2,
              size: SizedBox.fromSize(size: target.size),
              child: Padding(
                padding: _userPadding,
                child: Text(text, style: style),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 单行输入。发送按钮和键盘的发送动作走同一条路径。
class TangyuanInputBar extends StatefulWidget {
  const TangyuanInputBar({
    super.key,
    required this.onSend,
    this.hintText = '想说什么都可以…',
    this.enabled = true,
  });

  final ValueChanged<String> onSend;
  final String hintText;
  final bool enabled;

  @override
  State<TangyuanInputBar> createState() => _TangyuanInputBarState();
}

class _TangyuanInputBarState extends State<TangyuanInputBar> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send() {
    final message = _controller.text.trim();
    if (!widget.enabled || message.isEmpty) return;
    _controller.clear();
    _focus.requestFocus();
    widget.onSend(message);
  }

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.body.copyWith(color: AppColors.textPrimary);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_controller, _focus]),
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        enabled: widget.enabled,
        maxLines: 1,
        maxLength: _inputLimit,
        textInputAction: TextInputAction.send,
        style: style,
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: style.copyWith(color: AppColors.textHint),
          border: InputBorder.none,
          counterText: '',
          isCollapsed: true,
        ),
        onEditingComplete: () {},
        onSubmitted: (_) => _send(),
      ),
      builder: (context, field) {
        final active = widget.enabled && _controller.text.trim().isNotEmpty;
        final glint =
            widget.enabled &&
            !reduced &&
            !_focus.hasFocus &&
            _controller.text.isEmpty;
        return _PearlMotion(
          breathing: false,
          moving: glint,
          builder:
              (phase) => _surface(
                kind: _Kind.input,
                radius: _inputHeight / 2,
                phase: phase,
                size: const SizedBox(
                  width: double.infinity,
                  height: _inputHeight,
                ),
                child: Padding(
                  padding: _inputPadding,
                  child: Row(
                    children: [
                      Expanded(child: field!),
                      const SizedBox(width: _sendGap),
                      TextFieldTapRegion(
                        child: Semantics(
                          label: '发送',
                          button: true,
                          enabled: active,
                          child: PressableScale(
                            pressedScale: _sendPress,
                            spring: AppMotion.pressSpring,
                            onTap: active ? _send : null,
                            child: Container(
                              width: _sendDiameter,
                              height: _sendDiameter,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color:
                                    active
                                        ? AppColors.babyBlue
                                        : AppColors.sand,
                              ),
                              child: Icon(
                                Icons.arrow_upward_rounded,
                                size: _sendIcon,
                                color:
                                    active
                                        ? AppColors.textPrimary
                                        : AppColors.textHint,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        );
      },
    );
  }
}

/// 背板、珠光和文字共用一个尺寸。文字不参与球体的呼吸和扫光重绘。
enum _Kind { tangyuan, user, input }

Widget _surface({
  required double radius,
  required Widget size,
  required Widget child,
  _Kind kind = _Kind.tangyuan,
  Animation<double> phase = kAlwaysDismissedAnimation,
  bool sweep = false,
}) {
  final user = kind == _Kind.user;
  return Stack(
    clipBehavior: Clip.none,
    children: [
      size,
      Positioned.fill(
        child: GlassSurface(
          borderRadius: radius,
          blur: _frostBlur,
          veilOpacity: user ? _userVeil : _veil,
          tint: AppColors.babyBlue.withValues(alpha: user ? _userTint : _tint),
          rimWidth: _rimWidth,
          rimStrength: _rimStrength,
          contentPadding: EdgeInsets.zero,
        ),
      ),
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(painter: _PearlShape(phase, kind, radius)),
        ),
      ),
      if (sweep)
        Positioned.fill(
          key: const ValueKey('sweep'),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: const _Sweep(),
          ),
        ),
      Positioned.fill(
        key: const ValueKey('content'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: child,
        ),
      ),
    ],
  );
}

class _PearlMotion extends StatefulWidget {
  const _PearlMotion({
    super.key,
    required this.breathing,
    required this.moving,
    required this.builder,
  });
  final bool breathing;
  final bool moving;
  final Widget Function(Animation<double> phase) builder;

  @override
  State<_PearlMotion> createState() => _PearlMotionState();
}

class _PearlMotionState extends State<_PearlMotion>
    with SingleTickerProviderStateMixin {
  late final _phase = AnimationController(vsync: this, duration: _breathPeriod);

  @override
  void initState() {
    super.initState();
    if (widget.moving) _phase.repeat();
  }

  @override
  void didUpdateWidget(_PearlMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.breathing && !oldWidget.breathing) {
      _phase.reset();
      _phase.repeat();
    } else if (widget.moving != oldWidget.moving) {
      if (widget.moving) {
        _phase.repeat();
      } else {
        _phase.stop();
      }
    }
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scalePhase = widget.breathing ? _phase : kAlwaysDismissedAnimation;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: scalePhase,
        child: widget.builder(_phase),
        builder: (context, child) {
          final breath = (1 - math.cos(scalePhase.value * 2 * math.pi)) / 2;
          return Transform.scale(
            alignment: Alignment.centerLeft,
            origin: const Offset(_diameter / 2, 0),
            scale: 1 + _breathScale * breath,
            child: child,
          );
        },
      ),
    );
  }
}

/// 同一条轮廓从圆球长成带尾角的气泡。珠光沿表面展开，不额外绘制内球。
class _PearlShape extends CustomPainter {
  _PearlShape(this.phase, this.kind, this.radius) : super(repaint: phase);

  final Animation<double> phase;
  final _Kind kind;
  final double radius;

  static const _white = AppColors.surface;
  // 浅蓝高光、天蓝中间色和深蓝折射共用项目的蓝色色板。
  static final _ice = Color.lerp(AppColors.babyBlue, _white, .62)!;
  static final _skyBlue =
      HSLColor.fromColor(AppColors.accentBlue).withSaturation(.78).toColor();
  static final _blue =
      HSLColor.fromColor(
        AppColors.babyBlue,
      ).withSaturation(.90).withLightness(.61).toColor();
  static final _deepBlue =
      HSLColor.fromColor(
        Color.lerp(_blue, AppColors.homeNight, .38)!,
      ).withSaturation(.82).toColor();
  static final _spark =
      Path()
        ..moveTo(0, -1)
        ..quadraticBezierTo(.1, -.1, .85, 0)
        ..quadraticBezierTo(.1, .1, 0, 1)
        ..quadraticBezierTo(-.1, .1, -.85, 0)
        ..quadraticBezierTo(-.1, -.1, 0, -1);

  Path _outline(Size size, double open) {
    final w = size.width, h = size.height;
    final r = math.min(radius, size.shortestSide / 2);
    final tip =
        kind == _Kind.input
            ? 0.0
            : open * math.min(1.0, (w - r * 2).abs() / 18);
    // 圆弧的贝塞尔控制点随展开进度分开，左下角和下边缘相切。
    const arc = .552285; // 用三次贝塞尔逼近四分之一圆。
    final k = r * arc;
    final shoulder = r + (w / 2 - r) * (1 - open);
    final control = shoulder * (1 - arc);
    return Path()
      ..moveTo(shoulder, 0)
      ..lineTo(w - shoulder, 0)
      ..cubicTo(w - control, 0, w, r - k, w, r)
      ..lineTo(w, h - r)
      ..cubicTo(w, h - r + k, w - r + k, h, w - r, h)
      ..lineTo(r + 6 * tip, h)
      ..cubicTo(
        r - 3 * tip,
        h,
        r - 6 * tip,
        h + tip * 2,
        r - 3 * tip,
        h + _tipHeight * tip,
      )
      ..cubicTo(
        r - 10 * tip,
        h + tip * 6,
        r - 8 * tip,
        h - tip,
        r - 12 * tip,
        h - 3 * tip,
      )
      ..cubicTo(r - k - 5 * tip, h - 6 * tip, 0, h - r + k - 4 * tip, 0, h - r)
      ..lineTo(0, r)
      ..cubicTo(0, r - k, control, 0, shoulder, 0)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height;
    final time = 2 * math.pi * phase.value;
    final open =
        kind == _Kind.tangyuan
            ? ((w - _diameter) / (_minimumSpeechWidth - _diameter)).clamp(
              0.0,
              1.0,
            )
            : 1.0;
    final orb = 1 - open;
    final glint = math.sin(time) * _glintTravel;
    final path = _outline(size, open);
    final rect = Offset.zero & size;
    final r = math.min(radius, size.shortestSide / 2);

    canvas.save();
    if (kind == _Kind.user) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    canvas.save();
    canvas.clipPath(path);
    // 打开时把饱和色让到边缘，中间保留文字所需的霜白底。
    final user = kind == _Kind.user;
    final body = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        _ice,
        Color.lerp(
          _skyBlue,
          AppColors.babyBlue,
          open,
        )!.withValues(alpha: 1 - (user ? .45 : .66) * open),
        _blue.withValues(alpha: 1 - (user ? .52 : .68) * open),
      ],
    );
    canvas.drawPath(path, Paint()..shader = body.createShader(rect));
    final intensity =
        kind == _Kind.input
            ? .32
            : kind == _Kind.user
            ? .50
            : 1.0;
    final light = Color.lerp(_white, AppColors.babyBlue, orb)!;
    final color = Color.lerp(AppColors.babyBlue, _deepBlue, .62 + .38 * orb)!;
    _wave(canvas, size, open, time, light, color, intensity, top: false);
    _wave(
      canvas,
      size,
      open,
      time * 2 + 1.4,
      _ice,
      _skyBlue,
      intensity,
      top: true,
    );
    // 展开时减淡中心的颜色，给文字留出清透的区域。
    if (open > 0) {
      canvas.drawPath(
        path,
        Paint()..color = _white.withValues(alpha: open * (user ? .12 : .25)),
      );
    }
    if (orb > 0) {
      final center = Offset(w / 2 + glint, h / 2 + math.sin(2 * time) * 1.8);
      _shine(canvas, center, 18, 18, 0, .34 * orb);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(.17 * math.sin(time));
      canvas.scale(orb * (9.4 + math.sin(2 * time)));
      canvas.drawPath(_spark, Paint()..color = _white.withValues(alpha: orb));
      canvas.restore();
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _blue.withValues(alpha: .46),
            _white.withValues(alpha: .15),
            _ice.withValues(alpha: .42),
            _deepBlue.withValues(alpha: .45),
          ],
          stops: const [0, .26, .67, 1],
        ).createShader(rect)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    final reach = math.min(46.0, r * .62 + open * w * .12);
    _shine(
      canvas,
      Offset(w * .65 + glint, 5 + orb * 2),
      reach,
      2.3 + orb * 1.5,
      .21 * orb,
      .98,
    );
    _shine(canvas, Offset(4.3, r * .85 + glint * .45), 2.8, r * .49, .18, .96);
    _shine(canvas, Offset(w - 4.5, h - r * .86), 2.8, r * .49, .15, .98);
    _shine(canvas, Offset(w * .37, h - 3), reach * .92, 2.3, -.07 * orb, .96);
    if (orb > 0) {
      _shine(
        canvas,
        Offset(r * .51 + glint * .4, r * .48),
        6.7,
        2.5,
        -.64,
        .9 * orb,
      );
    }
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _blue.withValues(alpha: .55),
            _white,
            AppColors.babyBlue,
            _white,
            _deepBlue.withValues(alpha: .49),
          ],
        ).createShader(rect),
    );
    canvas.restore();
  }

  void _wave(
    Canvas canvas,
    Size size,
    double open,
    double t,
    Color light,
    Color shade,
    double intensity, {
    required bool top,
  }) {
    final w = size.width, h = size.height;
    final amount = 1 - open;
    canvas.save();
    if (top) {
      canvas.translate(w, h);
      canvas.rotate(math.pi);
    }
    final baseline = h * (.47 + .28 * open);
    final depth = h * (.125 + .235 * amount);
    final wave =
        Path()
          ..moveTo(-1, baseline + .22 * depth)
          ..cubicTo(
            w * .36,
            baseline - depth * (1.4 + .65 * math.sin(t)),
            w * .66,
            baseline + depth * (1.7 + .63 * math.cos(t)),
            w + 1,
            baseline - .38 * depth,
          )
          ..lineTo(w + 1, h + _tipHeight)
          ..lineTo(-1, h + _tipHeight)
          ..close();
    final alpha = intensity * (1 - .35 * open);
    // 展开后仍按球的高度采样渐变，避免光带在长句中变成一条竖斑。
    final slant = .18 * math.min(1.0, h / w);
    canvas.drawPath(
      wave,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(-slant, .32 * open + .1 * math.sin(t)),
          end: Alignment(slant, 1 + .16 * open),
          colors: [
            light.withValues(alpha: .83 * alpha),
            shade.withValues(alpha: .97 * alpha),
            light.withValues(alpha: .82 * alpha),
          ],
          stops: const [0, .58, 1],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      wave,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .94
        ..color = _white.withValues(alpha: .83 * alpha),
    );
    canvas.restore();
  }

  void _shine(
    Canvas canvas,
    Offset center,
    double rx,
    double ry,
    double turn,
    double opacity,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(turn);
    canvas.scale(rx, ry);
    const rect = Rect.fromLTRB(-1, -1, 1, 1);
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _white.withValues(alpha: opacity),
            _white.withValues(alpha: opacity * .7),
            _white.withValues(alpha: 0),
          ],
          stops: const [0, .38, 1],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PearlShape old) =>
      old.phase != phase || old.kind != kind || old.radius != radius;
}

class _Sweep extends StatefulWidget {
  const _Sweep();

  @override
  State<_Sweep> createState() => _SweepState();
}

class _SweepState extends State<_Sweep> with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: _sweepPeriod,
  )..repeat();

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _progress,
        builder:
            (context, child) => FractionalTranslation(
              translation: Offset(_progress.value * 2 - 1, 0),
              child: child,
            ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-.46, -.46),
              end: const Alignment(.46, .46),
              colors: [
                AppColors.babyBlue.withValues(alpha: 0),
                AppColors.babyBlue.withValues(alpha: .38),
                AppColors.surface.withValues(alpha: .92),
                AppColors.babyBlue.withValues(alpha: .28),
                AppColors.babyBlue.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

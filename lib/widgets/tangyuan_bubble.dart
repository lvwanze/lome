import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/glass_surface.dart';
import 'package:lome/widgets/pressable_scale.dart';

enum TangyuanBubbleState { idle, loading, failed }

/// 汤圆的回复。调用方控制文本和状态，失败时点击同一气泡重试。
class TangyuanBubble extends StatefulWidget {
  const TangyuanBubble({
    super.key,
    required this.text,
    this.state = TangyuanBubbleState.idle,
    this.onTap,
  });

  final String text;
  final TangyuanBubbleState state;
  final VoidCallback? onTap;

  @override
  State<TangyuanBubble> createState() => _TangyuanBubbleState();
}

class _TangyuanBubbleState extends State<TangyuanBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  late final _entrance = _motion.drive(CurveTween(curve: AppMotion.standard));
  Timer? _tapGuard;
  bool _reduceMotion = false;

  bool get _loading => widget.state == TangyuanBubbleState.loading;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: AppMotion.medium,
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _motion.value = 1;
    } else if (_loading && !_motion.isAnimating) {
      _motion.repeat(period: AppMotion.slow * 3);
    }
  }

  @override
  void didUpdateWidget(TangyuanBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_reduceMotion) return;
    if (oldWidget.state == widget.state && oldWidget.text == widget.text) {
      return;
    }
    if (_loading) {
      _motion.repeat(period: AppMotion.slow * 3);
    } else if (widget.state == TangyuanBubbleState.idle) {
      _motion.forward(from: 0);
    } else {
      _motion.value = 1;
    }
  }

  void _tap() {
    // 同步加锁，覆盖父组件尚未切到 loading 的那一帧。
    if (_tapGuard != null || _loading) return;
    _tapGuard = Timer(AppMotion.slow, () => _tapGuard = null);
    widget.onTap?.call();
  }

  @override
  void dispose() {
    _tapGuard?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canTap = !_loading && widget.onTap != null;
    final failed = widget.state == TangyuanBubbleState.failed;
    return Semantics(
      button: widget.onTap != null,
      enabled: canTap,
      liveRegion: true,
      child: PressableScale(
        onTap: canTap ? _tap : null,
        spring: AppMotion.pressSpring,
        pressedScale: 0.98,
        child: GlassSurface(
          tint: AppColors.surfaceGlass,
          rimWidth: 1,
          blur: 0,
          contentPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              if (_loading && !_reduceMotion)
                Positioned.fill(child: _ThinkingGlow(progress: _motion)),
              Padding(
                padding: const EdgeInsets.all(AppTextStyles.spacingM),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.accentPurple,
                      size: 20,
                    ),
                    const SizedBox(width: AppTextStyles.spacingS),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _message(),
                          const SizedBox(height: AppTextStyles.spacingXS),
                          Text(
                            'AI 生成，仅供参考',
                            style: AppTextStyles.caption.apply(
                              color: AppColors.textSecondary,
                              fontSizeDelta: -1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.onTap != null && !_loading) ...[
                      const SizedBox(width: AppTextStyles.spacingS),
                      Icon(
                        failed
                            ? Icons.refresh_rounded
                            : Icons.chevron_right_rounded,
                        color: AppColors.secondary,
                        size: 18,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _message() {
    final body = AppTextStyles.body.copyWith(color: AppColors.textPrimary);
    return switch (widget.state) {
      TangyuanBubbleState.loading => Text('汤圆正在想…', style: body),
      TangyuanBubbleState.failed => Text(
        '汤圆没听清，再点一次',
        strutStyle: StrutStyle.fromTextStyle(body),
        style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
      ),
      TangyuanBubbleState.idle => AnimatedBuilder(
        animation: _entrance,
        child: Text(widget.text, style: body),
        builder:
            (context, child) => Transform.translate(
              offset: Offset(0, 10 * (1 - _entrance.value)),
              child: Opacity(opacity: _entrance.value, child: child),
            ),
      ),
    };
  }
}

/// 仅移动文字下方的光带，玻璃、文字与外层列表保持静止。
class _ThinkingGlow extends StatelessWidget {
  const _ThinkingGlow({required this.progress});

  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: progress,
        builder:
            (context, child) => FractionalTranslation(
              translation: Offset(2 * progress.value - 1, 0),
              child: child,
            ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-0.7, -0.4),
              end: const Alignment(0.7, 0.4),
              colors: [
                AppColors.babyBlue.withValues(alpha: 0),
                AppColors.babyBlue.withValues(alpha: 0.55),
                AppColors.surface,
                AppColors.primary.withValues(alpha: 0.36),
                AppColors.primary.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

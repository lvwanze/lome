import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:rive/rive.dart' as rive;

/// 仅在服务器确认寄出后展示。R9.5 的 send 画板未发布时仍可跳过和返回。
class SlowLetterSent extends StatefulWidget {
  const SlowLetterSent({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<SlowLetterSent> createState() => _SlowLetterSentState();
}

class _SlowLetterSentState extends State<SlowLetterSent> {
  static const duration = Duration(seconds: 2);
  rive.File? file;
  rive.RiveWidgetController? controller;
  Timer? timer;
  bool done = false;

  @override
  void initState() {
    super.initState();
    timer = Timer(duration, _complete);
    // 沿用 main.dart 的预载结果，缺少原生运行时时不重复初始化。
    if (rive.RiveNative.isInitialized) _load();
  }

  Future<void> _load() async {
    try {
      final loaded = await rive.File.asset(
        'assets/rive/letter.riv',
        riveFactory: rive.Factory.rive,
      );
      if (loaded == null) return;
      if (!mounted || done) {
        loaded.dispose();
        return;
      }
      file = loaded;
      final player = rive.RiveWidgetController(
        loaded,
        artboardSelector: rive.ArtboardSelector.byName('send'),
        stateMachineSelector: rive.StateMachineSelector.byDefault(),
      );
      controller = player;
      // R9.5 可由默认状态自动播放，或由同名输入启动。
      // ignore: deprecated_member_use
      player.stateMachine.trigger('send')?.fire();
      // 资源加载耗时计入两秒，避免慢设备上重复等待。
      setState(() {});
    } catch (_) {
      // 缺少送信画板或运行时不可用，保留 Flutter 过渡。
    }
  }

  void _complete() {
    if (done || !mounted) return;
    done = true;
    timer?.cancel();
    widget.onDone();
  }

  @override
  void dispose() {
    timer?.cancel();
    controller?.dispose();
    file?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '跳过送信动画',
    child: GestureDetector(
      onTap: _complete,
      behavior: HitTestBehavior.opaque,
      child: ColoredBox(
        color: AppColors.homeNight.withValues(alpha: 0.82),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: SizedBox(
                  width: 320,
                  height: 280,
                  child:
                      controller != null
                          ? rive.RiveWidget(
                            controller: controller!,
                            fit: rive.Fit.contain,
                            hitTestBehavior: rive.RiveHitTestBehavior.none,
                          )
                          : TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: duration,
                            curve: AppMotion.standard,
                            builder:
                                (_, value, child) => Transform.translate(
                                  offset: Offset(0, 48 - 88 * value),
                                  child: child,
                                ),
                            child: const Icon(
                              Icons.mark_email_read_outlined,
                              size: 88,
                              color: AppColors.babyBlue,
                            ),
                          ),
                ),
              ),
              Text(
                '信件已经寄出',
                style: AppTextStyles.title.copyWith(
                  color: AppColors.textOnDark,
                ),
              ),
              Text(
                '点按跳过',
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textOnDarkWarm,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 回执浮在返回后的页面上，所有触摸都交给下方的页面。
void showSlowLetterReceipt(BuildContext context) {
  final overlay = Overlay.of(context);
  final entry = OverlayEntry(
    builder:
        (_) => Positioned(
          left: 12,
          right: 12,
          top: 0,
          child: IgnorePointer(
            child: SafeArea(
              child: Center(
                child: TweenAnimationBuilder<double>(
                  duration: AppMotion.medium,
                  tween: Tween(begin: 0, end: 1),
                  builder:
                      (_, opacity, child) =>
                          Opacity(opacity: opacity, child: child),
                  child: Material(
                    color: AppColors.surfaceSheet,
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          '汤圆记下了这封信',
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
  );
  overlay.insert(entry);
  Timer(const Duration(seconds: 2), () {
    entry.remove();
    entry.dispose();
  });
}

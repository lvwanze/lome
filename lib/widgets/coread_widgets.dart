import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lome/services/coread_book.dart';
import 'package:lome/services/coread_session.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
export 'coread_annotation_panel.dart';

/// 阅读器维护 session，选段时调用 select。角标只在用户点按后发出跳转。
class CoreadBadge extends StatefulWidget {
  const CoreadBadge({super.key, required this.session, required this.onJump});
  final ReadingSession session;
  final ValueChanged<ReadingPosition> onJump;

  @override
  State<CoreadBadge> createState() => _CoreadBadgeState();
}

class _CoreadBadgeState extends State<CoreadBadge> with WidgetsBindingObserver {
  Timer? timer;
  bool foreground = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.session.ensureLoaded();
    timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (foreground && ModalRoute.of(context)?.isCurrent != false) {
        widget.session.refresh(periodic: true);
      }
    });
  }

  @override
  void didUpdateWidget(CoreadBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) widget.session.ensureLoaded();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground && ModalRoute.of(context)?.isCurrent != false) {
      widget.session.refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (_, child) {
      final session = widget.session;
      if (session.failed) {
        return AppButton(
          label: '同步失败，点此重试',
          size: AppButtonSize.small,
          onPressed: session.refresh,
        );
      }
      final question = session.remoteQuestion;
      final target =
          question == null
              ? session.partner
              : session.book.locate(question.anchor);
      if (target == null) return const SizedBox.shrink();
      final same = target == session.position;
      final text = question?.text.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
      final summary =
          text.characters.length > 10 ? '${text.characters.take(10)}…' : text;
      final label =
          question != null
              ? 'TA 召唤汤圆问了“$summary”'
              : same
              ? 'TA 最近也在这里留了批注'
              : 'TA 的批注 · 第 ${target.chapter + 1} 章第 ${target.paragraph + 1} 段';
      if (same) return Text(label, style: AppTextStyles.navLabel);
      return Align(
        alignment: Alignment.centerLeft,
        child: AppButton(
          label: label,
          icon: Icons.bookmark_outline,
          size: AppButtonSize.small,
          onPressed: () => widget.onJump(target),
        ),
      );
    },
  );
}

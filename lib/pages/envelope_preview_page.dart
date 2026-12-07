import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lome/pages/my_letters_page.dart';
import 'package:lome/pages/slow_letter_open_page.dart';
import 'package:lome/services/letter_store.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_network_image.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:lome/widgets/envelope_template.dart';

class EnvelopePreviewPage extends StatefulWidget {
  const EnvelopePreviewPage({
    super.key,
    required this.letter,
    this.recipient = '自己',
    this.onOpened,
  });

  final Letter letter;
  final String recipient;
  final ValueChanged<Letter>? onOpened;

  @override
  State<EnvelopePreviewPage> createState() => _EnvelopePreviewPageState();
}

class _EnvelopePreviewPageState extends State<EnvelopePreviewPage> {
  late Letter _letter;
  List<Letter> _inTransitLetters = const [];
  int _inTransitIndex = -1;
  Timer? _ticker;
  double _envelopeScale = 1.0;
  bool _openingLetter = false;

  @override
  void initState() {
    super.initState();
    _letter = widget.letter;
    _loadInTransitLetters();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _onTapWithHaptic(VoidCallback action) {
    if (ModalRoute.of(context)?.isCurrent == false) return;
    if (Theme.of(context).platform == TargetPlatform.iOS ||
        Theme.of(context).platform == TargetPlatform.android) {
      HapticFeedback.lightImpact();
    }
    action();
  }

  Future<void> _loadInTransitLetters() async {
    try {
      final letters = await LetterStore.load();
      if (!mounted) return;
      final inTransit = LetterStore.inTransitOf(
        letters,
        fromMe: _letter.fromMe,
      );
      if (_letter.stage == LetterStage.inTransit &&
          !inTransit.any((letter) => letter.id == _letter.id)) {
        inTransit.insert(0, _letter);
      }
      setState(() {
        _inTransitLetters = inTransit;
        _inTransitIndex = inTransit.indexWhere(
          (letter) => letter.id == _letter.id,
        );
      });
    } catch (_) {}
  }

  void _switchInTransitLetter(int target) {
    if (target < 0 || target >= _inTransitLetters.length) return;
    setState(() {
      _inTransitIndex = target;
      _letter = _inTransitLetters[target];
    });
  }

  String get _currentRecipient {
    final label = _letter.recipientLabel.trim();
    return label.isEmpty ? widget.recipient : label;
  }

  String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}年$month月$day日';
  }

  String _formatDateTime(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '${_formatDate(value)} $hour:$minute';
  }

  double get _progress {
    final total = _letter.deliverAt.difference(_letter.sentAt).inSeconds;
    if (total <= 0) return 1.0;
    final passed = DateTime.now().difference(_letter.sentAt).inSeconds;
    return (passed / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/cloud_bg.png', fit: BoxFit.cover),
          ColoredBox(color: AppColors.surface.withValues(alpha: 0.10)),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppTextStyles.spacingL,
                        0,
                        AppTextStyles.spacingL,
                        AppTextStyles.spacingL,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppPageHeader(
                            title: '信封预览',
                            bottomGap: AppTextStyles.spacingS,
                            onBack:
                                () => _onTapWithHaptic(
                                  () => Navigator.maybePop(context),
                                ),
                          ),
                          Text(
                            _letter.code,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.body,
                          ),
                          const SizedBox(height: AppTextStyles.spacingM),
                          _buildProgressBar(),
                          const SizedBox(height: AppTextStyles.spacingXL),
                          _buildEnvelope(),
                          const SizedBox(height: AppTextStyles.spacingL),
                          _buildStatusCard(),
                          const SizedBox(height: AppTextStyles.spacingL),
                          _buildBottomNavBar(),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    final progress = _progress;
    final inTransit = _letter.stage == LetterStage.inTransit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(
          value: progress,
          color: AppColors.sage,
          backgroundColor: AppColors.sageSoft,
          minHeight: 8,
          borderRadius: BorderRadius.circular(6),
          semanticsLabel: '信件寄送进度',
        ),
        const SizedBox(height: AppTextStyles.spacingS),
        Text(
          inTransit ? '信件已走过 ${(progress * 100).round()}% 的路程' : '这封信已经走完全程',
          style: AppTextStyles.body,
        ),
      ],
    );
  }

  Widget _buildEnvelope() {
    final width = MediaQuery.of(context).size.width;
    final envelopeWidth = width < 600 ? width - 60 : 340.0;
    final stage = _letter.stage;

    return Center(
      child: GestureDetector(
        onTapDown: (_) => setState(() => _envelopeScale = 0.97),
        onTapUp: (_) => setState(() => _envelopeScale = 1.0),
        onTapCancel: () => setState(() => _envelopeScale = 1.0),
        onTap: () => _onTapWithHaptic(_handleEnvelopeTap),
        child: AnimatedScale(
          duration: AppMotion.press,
          curve: AppMotion.standard,
          scale: _envelopeScale,
          child: SizedBox(
            width: envelopeWidth,
            child: AspectRatio(
              aspectRatio: 1 / 0.66,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: EnvelopeTemplate(
                      borderRadius: 18,
                      shadowColor: AppColors.shadow.withValues(alpha: 0.06),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: SizedBox(
                      width: 54,
                      height: 72,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset('assets/images/1.png', fit: BoxFit.fill),
                          if (stage != LetterStage.inTransit &&
                              _letter.images.isNotEmpty)
                            Positioned.fill(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  11,
                                  14,
                                  11,
                                  16,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: AppNetworkImage(
                                    _letter.images.first,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (_, __, ___) => const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, -0.20),
                    child: SizedBox(
                      width: 112,
                      height: 44,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Image.asset(
                            'assets/images/封口贴图案.png',
                            fit: BoxFit.contain,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'to (${_currentRecipient.trim().isEmpty ? '你' : _currentRecipient.trim()})',
                                maxLines: 1,
                                textAlign: TextAlign.center,
                                style: AppTextStyles.navLabel,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    bottom: 12,
                    child: Text(
                      stage == LetterStage.inTransit
                          ? '正在路上'
                          : stage == LetterStage.delivered
                          ? '轻点拆开信封'
                          : '已拆封',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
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

  Widget _buildStatusCard() {
    return AppCard(
      child: Column(
        children: [
          _buildStatusRow(),
          if (_inTransitLetters.length > 1 && _inTransitIndex >= 0) ...[
            const SizedBox(height: AppTextStyles.spacingM),
            _buildTransitPager(),
          ],
          const SizedBox(height: AppTextStyles.spacingS),
          _buildDeliveryText(),
        ],
      ),
    );
  }

  Widget _buildStatusRow() {
    final stage = _letter.stage;
    final remaining = _letter.remaining;
    final inTransit = stage == LetterStage.inTransit;
    final statusText = switch (stage) {
      LetterStage.inTransit => '正在寄送中',
      LetterStage.delivered => '已送达',
      LetterStage.opened => '已拆封',
    };

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppTextStyles.spacingS,
      runSpacing: AppTextStyles.spacingXS,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              inTransit
                  ? Icons.send_rounded
                  : Icons.check_circle_outline_rounded,
              color: inTransit ? AppColors.secondary : AppColors.success,
              size: 18,
            ),
            const SizedBox(width: AppTextStyles.spacingXS),
            Flexible(child: Text(statusText, style: AppTextStyles.cardTitle)),
          ],
        ),
        Text(
          switch (stage) {
            LetterStage.inTransit =>
              '还有 ${remaining.inDays} 天 ${remaining.inHours % 24} 小时',
            LetterStage.delivered => '轻点信封即可拆开',
            LetterStage.opened => '已经收进回忆里',
          },
          textAlign: TextAlign.center,
          style: AppTextStyles.body,
        ),
      ],
    );
  }

  Widget _buildTransitPager() {
    final total = _inTransitLetters.length;
    return Column(
      children: [
        Text(
          '在途信件 ${_inTransitIndex + 1} / $total',
          textAlign: TextAlign.center,
          style: AppTextStyles.body,
        ),
        const SizedBox(height: AppTextStyles.spacingS),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppTextStyles.spacingS,
          runSpacing: AppTextStyles.spacingS,
          children: [
            AppButton(
              label: '上一封',
              icon: Icons.chevron_left,
              size: AppButtonSize.small,
              variant: AppButtonVariant.secondary,
              onPressed:
                  _inTransitIndex > 0
                      ? () => _onTapWithHaptic(
                        () => _switchInTransitLetter(_inTransitIndex - 1),
                      )
                      : null,
            ),
            AppButton(
              label: '下一封',
              icon: Icons.chevron_right,
              size: AppButtonSize.small,
              variant: AppButtonVariant.secondary,
              onPressed:
                  _inTransitIndex < total - 1
                      ? () => _onTapWithHaptic(
                        () => _switchInTransitLetter(_inTransitIndex + 1),
                      )
                      : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDeliveryText() {
    final stage = _letter.stage;
    final String text;
    if (stage == LetterStage.inTransit) {
      text = '预计 ${_formatDateTime(_letter.deliverAt)} 送达';
    } else if (stage == LetterStage.delivered) {
      text = '${_formatDateTime(_letter.deliverAt)} 已送达';
    } else {
      text = '${_formatDateTime(_letter.openedAt ?? _letter.deliverAt)} 已拆封';
    }
    return Center(
      child: Text(text, textAlign: TextAlign.center, style: AppTextStyles.body),
    );
  }

  Widget _buildBottomNavBar() {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppTextStyles.spacingS,
      runSpacing: AppTextStyles.spacingS,
      children: [
        AppButton(
          label: '信件列表',
          icon: Icons.mail_outline,
          size: AppButtonSize.small,
          variant: AppButtonVariant.secondary,
          onPressed: () => _onTapWithHaptic(_openLetterList),
        ),
        AppButton(
          label: switch (_letter.stage) {
            LetterStage.inTransit => '查看送达',
            LetterStage.delivered => '拆信',
            LetterStage.opened => '读信',
          },
          size: AppButtonSize.small,
          onPressed: () => _onTapWithHaptic(_handleEnvelopeTap),
        ),
        AppButton(
          label: '信件快照',
          icon: Icons.schedule,
          size: AppButtonSize.small,
          variant: AppButtonVariant.secondary,
          onPressed: () => _onTapWithHaptic(_showSnapshot),
        ),
      ],
    );
  }

  Future<void> _handleEnvelopeTap() async {
    final letter = _letter;
    if (letter.stage == LetterStage.inTransit) {
      AppToast.info(
        context,
        '这封信还在路上，还有 ${letter.remaining.inDays} 天 '
        '${letter.remaining.inHours % 24} 小时到达',
      );
      return;
    }
    if (_openingLetter) return;
    _openingLetter = true;
    try {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder:
              (_) => SlowLetterOpenPage(
                letterId: letter.id,
                letterNo: letter.code,
                recipientLabel: _currentRecipient,
              ),
        ),
      );
      if (mounted) widget.onOpened?.call(letter);
    } finally {
      _openingLetter = false;
    }
  }

  void _showSnapshot() {
    final letter = _letter;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surfaceSheet,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) {
        return _PreviewSnapshotSheet(
          letter: letter,
          recipient: _currentRecipient,
          formatDateTime: _formatDateTime,
        );
      },
    );
  }

  void _openLetterList() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MyLettersPage(receivedOnly: !_letter.fromMe),
      ),
    );
  }
}

class _PreviewSnapshotSheet extends StatelessWidget {
  const _PreviewSnapshotSheet({
    required this.letter,
    required this.recipient,
    required this.formatDateTime,
  });

  final Letter letter;
  final String recipient;
  final String Function(DateTime) formatDateTime;

  String get _stageText {
    switch (letter.stage) {
      case LetterStage.inTransit:
        return '寄送中';
      case LetterStage.delivered:
        return '待拆开';
      case LetterStage.opened:
        return '已拆封';
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppTextStyles.spacingL,
            0,
            AppTextStyles.spacingL,
            AppTextStyles.spacingL,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppTextStyles.spacingM,
                runSpacing: AppTextStyles.spacingXS,
                children: [
                  Text(letter.code, style: AppTextStyles.body),
                  Text(_stageText, style: AppTextStyles.body),
                ],
              ),
              const SizedBox(height: AppTextStyles.spacingM),
              Text(letter.title, style: AppTextStyles.dialogTitle),
              const SizedBox(height: AppTextStyles.spacingS),
              Text(
                'to（$recipient） · ${formatDateTime(letter.sentAt)} 寄出',
                style: AppTextStyles.body,
              ),
              const SizedBox(height: AppTextStyles.spacingM),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: AppTextStyles.spacingM),
              Text(
                letter.stage == LetterStage.inTransit
                    ? '这封信还在路上，等它到了再读吧。'
                    : letter.content,
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
              if (letter.images.isNotEmpty &&
                  letter.stage != LetterStage.inTransit) ...[
                const SizedBox(height: AppTextStyles.spacingM),
                Wrap(
                  spacing: AppTextStyles.spacingS,
                  runSpacing: AppTextStyles.spacingS,
                  children: [
                    for (final url in letter.images)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: AppNetworkImage(
                          url,
                          width: 96,
                          height: 96,
                          fit: BoxFit.cover,
                          errorBuilder:
                              (_, _, _) => const SizedBox.square(
                                dimension: 96,
                                child: ColoredBox(
                                  color: AppColors.sand,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppTextStyles.spacingL),
              AppButton(
                label: '收起来',
                size: AppButtonSize.medium,
                expand: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

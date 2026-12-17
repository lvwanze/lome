import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/services/letter_store.dart';
import 'package:lome/pages/slow_letter_open_page.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:lome/widgets/envelope_template.dart';
import 'package:lome/widgets/home_scene_background.dart';

class MyLettersPage extends StatefulWidget {
  const MyLettersPage({super.key, this.receivedOnly = false});

  final bool receivedOnly;

  @override
  State<MyLettersPage> createState() => _MyLettersPageState();
}

class _MyLettersPageState extends State<MyLettersPage> {
  static const Color _inkGreen = Color(0xFF7F9A5E);

  List<Letter> _letters = [];
  String _recipient = '(自拟称呼)';
  int _index = 0;
  bool _showHint = true;
  bool _loading = false;
  bool _loadFailed = false;

  double _envelopeScale = 1.0;

  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _loadLetters();
    _loadRecipient();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadLetters() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final letters = await LetterStore.load();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _letters =
            letters
                .where(
                  (letter) =>
                      widget.receivedOnly ? !letter.fromMe : letter.fromMe,
                )
                .toList();
        if (_index >= _letters.length) {
          _index = _letters.isEmpty ? 0 : _letters.length - 1;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = _letters.isEmpty;
      });
      if (_letters.isNotEmpty) {
        AppToast.error(context, '信件刷新失败，请稍后重试');
      }
    }
  }

  Future<void> _loadRecipient() async {
    try {
      final user = await AuthService().getUserInfo();
      final name = widget.receivedOnly ? user.nickname : user.partnerNickname;
      if (!mounted || name == null || name.isEmpty) return;
      setState(() => _recipient = name);
    } catch (_) {}
  }

  void _onTapWithHaptic(VoidCallback action) {
    if (Theme.of(context).platform == TargetPlatform.iOS ||
        Theme.of(context).platform == TargetPlatform.android) {
      HapticFeedback.lightImpact();
    }
    action();
  }

  void _goTo(int target) {
    if (_letters.isEmpty) return;
    final next = target.clamp(0, _letters.length - 1);
    if (next == _index) return;
    setState(() => _index = next);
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

  String _remainingShort(DateTime target) {
    var diff = target.difference(DateTime.now());
    if (diff.isNegative) diff = Duration.zero;
    final days = diff.inDays;
    final hours = diff.inHours % 24;
    final minutes = diff.inMinutes % 60;
    if (days > 0) return '还有 $days 天 $hours 小时';
    if (hours > 0) return '还有 $hours 小时 $minutes 分';
    return '还有 $minutes 分';
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final horizontalPadding = width < 600 ? 20.0 : 120.0;

    return Scaffold(
      backgroundColor: AppColors.homeNight,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 背景：与主页场景共用的夜色背景层。
          const HomeSceneBackground(),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Column(
                children: [
                  AppPageHeader(
                    title: widget.receivedOnly ? '收到的信' : '我的信件',
                    bottomGap: AppTextStyles.spacingM,
                  ),
                  if (_showHint) _buildInfoBar(),
                  const SizedBox(height: AppTextStyles.spacingM),
                  Expanded(child: _buildContent()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_loading && _letters.isEmpty) {
      return const AppStateView.loading(message: '正在加载信件…');
    }
    if (_loadFailed) {
      return AppStateView.error(message: '信件加载失败，请稍后重试', onRetry: _loadLetters);
    }
    if (_letters.isEmpty) {
      return const AppStateView.empty(
        message: '还没有信件',
        icon: Icons.mail_outline,
      );
    }
    return SingleChildScrollView(
      child: Column(
        children: [
          _buildEnvelope(),
          const SizedBox(height: AppTextStyles.spacingM),
          _buildPagerBar(),
          const SizedBox(height: AppTextStyles.spacingL),
          _buildStatusCard(),
          const SizedBox(height: AppTextStyles.spacingXL),
        ],
      ),
    );
  }

  Widget _buildInfoBar() {
    return AppCard(
      padding: const EdgeInsets.only(left: AppTextStyles.spacingM),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.textSecondary),
          const SizedBox(width: AppTextStyles.spacingS),
          Expanded(
            child: Text(
              widget.receivedOnly ? '信件送达后，轻点信封即可拆开。' : '轻点自己寄出的信，可随时查看文字和图片。',
              style: AppTextStyles.body,
            ),
          ),
          IconButton(
            tooltip: '关闭提示',
            onPressed: () => setState(() => _showHint = false),
            icon: const Icon(Icons.close, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildPagerBar() {
    final total = _letters.length;
    return AppCard(
      color: AppColors.surfaceSheet,
      padding: const EdgeInsets.all(AppTextStyles.spacingS),
      child: Row(
        children: [
          AppButton(
            label: '上一封',
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.small,
            onPressed:
                _index > 0
                    ? () => _onTapWithHaptic(() => _goTo(_index - 1))
                    : null,
          ),
          const SizedBox(width: AppTextStyles.spacingS),
          Expanded(
            child: Column(
              children: [
                if (total <= 10)
                  Row(
                    children: List.generate(total, (i) {
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: AnimatedContainer(
                            duration: AppMotion.base,
                            curve: AppMotion.standard,
                            height: 8,
                            decoration: BoxDecoration(
                              color:
                                  i == _index ? AppColors.sage : AppColors.sand,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      );
                    }),
                  )
                else
                  LinearProgressIndicator(
                    value: (_index + 1) / total,
                    minHeight: 8,
                    color: AppColors.sage,
                    backgroundColor: AppColors.sand,
                    borderRadius: BorderRadius.circular(4),
                  ),
                const SizedBox(height: AppTextStyles.spacingS),
                Text(
                  '第 ${_index + 1} / $total 封',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTextStyles.spacingS),
          AppButton(
            label: '下一封',
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.small,
            onPressed:
                _index < total - 1
                    ? () => _onTapWithHaptic(() => _goTo(_index + 1))
                    : null,
          ),
        ],
      ),
    );
  }

  Widget _buildEnvelope() {
    final letter = _letters[_index];
    final stage = letter.stage;
    final displayRecipient =
        letter.recipientLabel.trim().isEmpty
            ? _recipient
            : letter.recipientLabel.trim();
    final tipText = stage == LetterStage.delivered ? '轻点拆开信封' : '轻点查看快照';

    return GestureDetector(
      onTapDown: (_) => setState(() => _envelopeScale = 0.97),
      onTapUp: (_) => setState(() => _envelopeScale = 1.0),
      onTapCancel: () => setState(() => _envelopeScale = 1.0),
      onTap: () => _onTapWithHaptic(() => _openSnapshot(letter)),
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -200) _goTo(_index + 1);
        if (velocity > 200) _goTo(_index - 1);
      },
      child: AnimatedScale(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        scale: _envelopeScale,
        child: AspectRatio(
          aspectRatio: 1 / 0.66,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: EnvelopeTemplate(
                  borderRadius: 18,
                  shadowColor: _inkGreen.withValues(alpha: 0.18),
                  child: const SizedBox.expand(),
                ),
              ),
              Align(
                alignment: const Alignment(0, -0.14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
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
                                'to $displayRecipient',
                                maxLines: 1,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF82766F),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tipText,
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 1,
                        color: _inkGreen.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                bottom: 14,
                child: Text(
                  '寄出于 ${_formatDate(letter.sentAt)}',
                  style: GoogleFonts.notoSansSc(
                    fontSize: 13,
                    color: _inkGreen.withValues(alpha: 0.65),
                  ),
                ),
              ),
              Positioned(
                right: 10,
                top: 10,
                child: SizedBox(
                  width: 54,
                  height: 72,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset('assets/images/1.png', fit: BoxFit.fill),
                      if (stage == LetterStage.opened &&
                          letter.images.isNotEmpty)
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(11, 14, 11, 16),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: Image.network(
                                letter.images.first,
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    final letter = _letters[_index];
    final stage = letter.stage;
    final delivered = stage != LetterStage.inTransit;
    final opened = stage == LetterStage.opened;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _stageColor(stage).withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _stageLabel(stage),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _inkGreen,
                  ),
                ),
              ),
              const Spacer(),
              _buildDeliveryText(),
            ],
          ),
          const SizedBox(height: 16),
          _buildTimelineRow(
            done: true,
            iconBg: _inkGreen,
            text: '信件已寄出 · ${_formatDateTime(letter.sentAt)}',
          ),
          _buildTimelineConnector(),
          _buildTimelineRow(
            done: delivered,
            iconBg: _inkGreen,
            text: '信件送达 · ${_formatDate(letter.deliverAt)}',
          ),
          _buildTimelineConnector(),
          _buildTimelineRow(
            done: opened,
            iconBg: const Color(0xFFD7CBE3),
            text:
                opened ? '已拆封 · ${_formatDateTime(letter.openedAt!)}' : '等待拆开',
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineConnector() {
    return Row(
      children: [
        const SizedBox(
          width: 18,
          height: 12,
          child: Center(
            child: SizedBox(
              width: 1,
              child: ColoredBox(color: Color(0xFF7F9A5E)),
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildTimelineRow({
    required bool done,
    required Color iconBg,
    required String text,
  }) {
    return Row(
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: done ? iconBg : Colors.white.withValues(alpha: 0.65),
            shape: BoxShape.circle,
            border:
                done
                    ? null
                    : Border.all(
                      color: iconBg.withValues(alpha: 0.9),
                      width: 1.4,
                    ),
          ),
          child: Icon(
            done ? Icons.check : Icons.schedule,
            size: 11,
            color: done ? Colors.white : iconBg,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: Color(0xFF7B8A74)),
          ),
        ),
      ],
    );
  }

  Widget _buildDeliveryText() {
    final letter = _letters[_index];
    final stage = letter.stage;
    if (stage == LetterStage.inTransit) {
      return Text(
        _remainingShort(letter.deliverAt),
        style: TextStyle(
          fontSize: 12,
          color: _inkGreen.withValues(alpha: 0.75),
        ),
      );
    } else {
      return Text(
        '${_formatDate(letter.deliverAt)} 送达',
        style: TextStyle(
          fontSize: 12,
          color: _inkGreen.withValues(alpha: 0.75),
        ),
      );
    }
  }

  Future<void> _openSnapshot(Letter letter) async {
    final stage = letter.stage;
    if (stage != LetterStage.inTransit || !widget.receivedOnly) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (_) => SlowLetterOpenPage(
                letterId: letter.id,
                letterNo: letter.code,
                recipientLabel:
                    letter.recipientLabel.isEmpty
                        ? _recipient
                        : letter.recipientLabel,
              ),
        ),
      );
      if (mounted) await _loadLetters();
      return;
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _SnapshotSheet(
          letter: letter,
          recipient:
              letter.recipientLabel.isEmpty
                  ? _recipient
                  : letter.recipientLabel,
          formatDate: _formatDate,
          formatDateTime: _formatDateTime,
        );
      },
    );
  }

  Color _stageColor(LetterStage stage) {
    switch (stage) {
      case LetterStage.inTransit:
        return const Color(0xFFC9D9E8);
      case LetterStage.delivered:
        return const Color(0xFFBFD8CB);
      case LetterStage.opened:
        return const Color(0xFFD7CBE3);
    }
  }

  String _stageLabel(LetterStage stage) {
    switch (stage) {
      case LetterStage.inTransit:
        return '寄送中';
      case LetterStage.delivered:
        return '待拆开';
      case LetterStage.opened:
        return '已拆封';
    }
  }
}

class _SnapshotSheet extends StatelessWidget {
  const _SnapshotSheet({
    required this.letter,
    required this.recipient,
    required this.formatDate,
    required this.formatDateTime,
  });

  final Letter letter;
  final String recipient;
  final String Function(DateTime) formatDate;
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTextStyles.spacingM,
          0,
          AppTextStyles.spacingM,
          AppTextStyles.spacingM,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTextStyles.spacingL),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.82,
              ),
              child: AppCard(
                color: AppColors.surfaceSheet,
                borderRadius: AppTextStyles.spacingL,
                padding: const EdgeInsets.all(AppTextStyles.spacingM),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: AppTextStyles.spacingXS,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(
                              AppTextStyles.spacingXS,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTextStyles.spacingM),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppTextStyles.spacingS,
                                vertical: AppTextStyles.spacingXS,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.sageSoft,
                                borderRadius: BorderRadius.circular(
                                  AppTextStyles.spacingS,
                                ),
                              ),
                              child: Text(
                                letter.code,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.navLabel,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppTextStyles.spacingS),
                          Text(_stageText, style: AppTextStyles.navLabel),
                        ],
                      ),
                      const SizedBox(height: AppTextStyles.spacingM),
                      Text(letter.title, style: AppTextStyles.cardTitle),
                      const SizedBox(height: AppTextStyles.spacingS),
                      Text(
                        'to $recipient · ${formatDateTime(letter.sentAt)}',
                        style: AppTextStyles.body,
                      ),
                      const SizedBox(height: AppTextStyles.spacingS),
                      const Divider(color: AppColors.border),
                      const SizedBox(height: AppTextStyles.spacingS),
                      Text(letter.content, style: AppTextStyles.body),
                      if (letter.images.isNotEmpty) ...[
                        const SizedBox(height: AppTextStyles.spacingM),
                        Wrap(
                          spacing: AppTextStyles.spacingS,
                          runSpacing: AppTextStyles.spacingS,
                          children:
                              letter.images.map((url) {
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    AppTextStyles.spacingS,
                                  ),
                                  child: Image.network(
                                    url,
                                    width: 96,
                                    height: 96,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (_, __, ___) => const SizedBox.shrink(),
                                  ),
                                );
                              }).toList(),
                        ),
                      ],
                      const SizedBox(height: AppTextStyles.spacingM),
                      AppCard(
                        color: AppColors.background,
                        padding: const EdgeInsets.all(AppTextStyles.spacingS),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.schedule,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: AppTextStyles.spacingS),
                            Expanded(
                              child: Text(
                                letter.stage == LetterStage.inTransit
                                    ? '预计 ${formatDate(letter.deliverAt)} 送达'
                                    : '${formatDate(letter.deliverAt)} 送达',
                                style: AppTextStyles.body,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTextStyles.spacingM),
                      AppButton(
                        label: '收起来',
                        variant: AppButtonVariant.secondary,
                        size: AppButtonSize.medium,
                        expand: true,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lome/pages/envelope_preview_page.dart';
import 'package:lome/pages/my_letters_page.dart';
import 'package:lome/pages/slow_letter_editor_page.dart';
import 'package:lome/pages/slow_letter_open_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/services/letter_store.dart';
import 'package:lome/services/slow_letter_api.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:lome/widgets/usage_guide_sheet.dart';

class SlowMessageHomePage extends StatefulWidget {
  const SlowMessageHomePage({super.key});

  @override
  State<SlowMessageHomePage> createState() => _SlowMessageHomePageState();
}

class _SlowMessageHomePageState extends State<SlowMessageHomePage> {
  List<Letter> _letters = <Letter>[];
  String _partnerName = '对方';
  String _myName = '我';
  Map<String, dynamic>? _overviewCounts;
  int _loadRequest = 0;
  bool _hasLoadedLetters = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadLetters();
    _loadNames();
  }

  Future<void> _loadLetters() async {
    if (!mounted) return;
    final request = ++_loadRequest;
    if (_loadFailed) setState(() => _loadFailed = false);
    try {
      final letters = await LetterStore.load();
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _letters = letters;
        _overviewCounts = null;
        _hasLoadedLetters = true;
      });
      try {
        final overview = await SlowLetterApi.instance.overview();
        if (mounted && request == _loadRequest) {
          setState(
            () => _overviewCounts = overview['counts'] as Map<String, dynamic>?,
          );
        }
      } catch (_) {
        if (mounted && request == _loadRequest) {
          setState(() => _overviewCounts = null);
        }
      }
    } catch (_) {
      if (mounted && request == _loadRequest) {
        setState(() => _loadFailed = true);
      }
    }
  }

  int _count(String key, int fallback) {
    final value = _overviewCounts?[key];
    return value is num ? value.toInt() : fallback;
  }

  Future<void> _loadNames() async {
    try {
      final user = await AuthService().getUserInfo();
      if (!mounted) return;
      setState(() {
        final partner = user.partnerNickname;
        if (partner != null && partner.isNotEmpty) {
          _partnerName = partner;
        }
        final mine = user.nickname;
        if (mine.isNotEmpty) {
          _myName = mine;
        }
      });
    } catch (_) {}
  }

  void _onTapWithHaptic(VoidCallback action) {
    if (ModalRoute.of(context)?.isCurrent == false) return;
    if (Theme.of(context).platform == TargetPlatform.iOS ||
        Theme.of(context).platform == TargetPlatform.android) {
      HapticFeedback.lightImpact();
    }
    action();
  }

  void _openLetters({required bool receivedOnly}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MyLettersPage(receivedOnly: receivedOnly),
      ),
    ).then((_) => _loadLetters());
  }

  // ============ 点击在途信件处理 ============
  Future<void> _openLatestIncomingInTransit(List<Letter> letters) async {
    if (letters.isEmpty) {
      AppToast.info(context, '目前没有在途信件');
      return;
    }

    // 在途信件不应该直接打开，或者你可以引导到队友的预览页（如果是动画展示的话）
    // 按照正常逻辑，在途信件是不能拆开的，这里建议弹提示或者跳转队友的预览页（带倒计时）
    final letter = letters.first;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => EnvelopePreviewPage(
              letter: letter,
              recipient:
                  letter.recipientLabel.isEmpty
                      ? _partnerName
                      : letter.recipientLabel,
              onOpened: (_) => _loadLetters(),
            ),
      ),
    );
    if (mounted) _loadLetters();
  }

  // ============ 跳转你的编辑器页面 ============
  Future<void> _navigateToEditor() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SlowLetterEditorPage()),
    );
    if (mounted) _loadLetters();
  }

  // ============ 跳转你的开信页面 ============
  Future<void> _navigateToOpenLetter(Letter letter) async {
    // 拦截在途信件
    if (letter.stage == LetterStage.inTransit) {
      AppToast.info(context, '信件还在路上，等一等吧~');
      return;
    }

    // 修复：按照你截图里的参数要求传参
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => SlowLetterOpenPage(
              letterId: letter.id,
              letterNo: letter.code,
              recipientLabel:
                  letter.recipientLabel.isEmpty
                      ? _partnerName
                      : letter.recipientLabel,
            ),
      ),
    );
    if (mounted) _loadLetters();
  }

  String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}年$month月$day日';
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final horizontalPadding = width < 600 ? 20.0 : 120.0;

    final partnerInTransit = LetterStore.inTransitOf(_letters, fromMe: false);
    final partnerHistory = LetterStore.historyOf(_letters, fromMe: false);
    final myInTransit = LetterStore.inTransitOf(_letters, fromMe: true);
    final myHistory = LetterStore.historyOf(_letters, fromMe: true);
    final latest = LetterStore.latestReceived(_letters);

    return Scaffold(
      backgroundColor: AppColors.sage,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/slow_message_bg.png', fit: BoxFit.cover),
          Container(color: AppColors.surface.withValues(alpha: 0.06)),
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
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 10),
                          _buildTopBar(),
                          const SizedBox(height: 14),
                          _buildIntroBar(),
                          if (_loadFailed) ...[
                            const SizedBox(height: 10),
                            AppStateView.error(
                              message: '慢信加载失败，请重试',
                              onRetry: _loadLetters,
                            ),
                          ],
                          if (!_loadFailed && !_hasLoadedLetters)
                            const AppStateView.loading(message: '正在加载慢信…'),
                          if (_hasLoadedLetters) ...[
                            const SizedBox(height: 14),
                            _buildGroupCard(
                              title: '$_partnerName 的信',
                              children: [
                                _buildListTile(
                                  title: '$_partnerName的在途信件',
                                  count: _count(
                                    'receivedInTransit',
                                    partnerInTransit.length,
                                  ),
                                  hint:
                                      partnerInTransit.isEmpty
                                          ? '暂时没有在路上的信'
                                          : '最近一封 ${_formatDate(partnerInTransit.first.deliverAt)} 送达',
                                  onTap:
                                      () => _openLatestIncomingInTransit(
                                        partnerInTransit,
                                      ),
                                ),
                                _buildListDivider(),
                                _buildListTile(
                                  title: '$_partnerName的历史信件',
                                  count: _count(
                                    'receivedArchive',
                                    partnerHistory.length,
                                  ),
                                  hint:
                                      partnerHistory.isEmpty
                                          ? '还没有收到的信'
                                          : '最近一封 ${_formatDate(partnerHistory.first.deliverAt)} 已到达',
                                  onTap: () => _openLetters(receivedOnly: true),
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),
                            _buildReceivedLetterCard(latest),
                            const SizedBox(height: 22),
                            _buildGroupCard(
                              title: '$_myName 的信',
                              children: [
                                _buildListTile(
                                  title: '我的在途信件',
                                  count: _count(
                                    'sentInTransit',
                                    myInTransit.length,
                                  ),
                                  hint:
                                      myInTransit.isEmpty
                                          ? '还没有寄出的信'
                                          : '还有 ${_remaining(myInTransit.first.deliverAt)} 到达',
                                  onTap:
                                      () => _openLetters(receivedOnly: false),
                                ),
                                _buildListDivider(),
                                _buildListTile(
                                  title: '我的历史信件',
                                  count: _count(
                                    'sentArchive',
                                    myHistory.length,
                                  ),
                                  hint:
                                      myHistory.isEmpty
                                          ? '还没有寄出的信'
                                          : '共 ${myHistory.length} 封已到达',
                                  onTap:
                                      () => _openLetters(receivedOnly: false),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 120),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: AppTextStyles.spacingL),
              child: Center(
                child: AppButton(
                  label: '写一封信',
                  icon: Icons.edit_outlined,
                  size: AppButtonSize.medium,
                  onPressed: () => _onTapWithHaptic(_navigateToEditor),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _remaining(DateTime target) {
    var diff = target.difference(DateTime.now());
    if (diff.isNegative) diff = Duration.zero;
    if (diff.inDays > 0) return '${diff.inDays} 天 ${diff.inHours % 24} 小时';
    if (diff.inHours > 0) return '${diff.inHours} 小时';
    return '${diff.inMinutes} 分钟';
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: '返回',
              icon: Icons.arrow_back,
              variant: AppButtonVariant.secondary,
              size: AppButtonSize.small,
              onPressed: () => _onTapWithHaptic(() => Navigator.pop(context)),
            ),
          ),
        ),
        Text('慢信', style: AppTextStyles.title),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: '使用说明',
              icon: Icons.help_outline,
              variant: AppButtonVariant.secondary,
              size: AppButtonSize.small,
              onPressed: () => _onTapWithHaptic(_showHelp),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildIntroBar() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.surfaceGlass,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.hourglass_bottom,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '慢信会走上几天才送达，等待本身也是信件的一部分。',
                  style: AppTextStyles.body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupCard({
    required String title,
    required List<Widget> children,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceGlass,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadow,
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Text(title, style: AppTextStyles.cardTitle),
              ),
              const SizedBox(height: 6),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: const Divider(height: 1, color: AppColors.border),
    );
  }

  Widget _buildListTile({
    required String title,
    required int count,
    required String hint,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () => _onTapWithHaptic(onTap),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.sageSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$count 封',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 22,
              color: AppColors.secondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReceivedLetterCard(Letter? latest) {
    if (latest == null) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceGlass,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: const AppStateView.empty(
          message: '还没有收到信，等一等也会有好消息的。',
          icon: Icons.mark_email_unread_outlined,
        ),
      );
    }

    final stage = latest.stage;
    final isDelivered = stage == LetterStage.delivered;
    final isInTransit = stage == LetterStage.inTransit;

    return GestureDetector(
      onTap: () => _onTapWithHaptic(() => _navigateToOpenLetter(latest)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
        decoration: BoxDecoration(
          color: AppColors.surfaceGlass,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color:
                              isDelivered ? AppColors.sageSoft : AppColors.sky,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isDelivered ? Icons.check : Icons.schedule,
                          size: 11,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          isInTransit
                              ? '${latest.code} 预计 ${_formatDate(latest.deliverAt)} 送达'
                              : '${latest.code} 已于 ${_formatDate(latest.deliverAt)} 送达',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    latest.title.isEmpty ? '一封慢信' : latest.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.cardTitle,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isInTransit
                        ? '还有 ${_remaining(latest.deliverAt)}'
                        : stage == LetterStage.opened
                        ? '已拆开过，再看看 →'
                        : '拆开看看 →',
                    style: AppTextStyles.navLabel.copyWith(
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 88,
              height: 62,
              decoration: BoxDecoration(
                color: AppColors.sageSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Center(
                child: Icon(
                  Icons.mail_outline,
                  size: 34,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showHelp() {
    return showUsageGuide(context, '慢信怎么用', const [
      (title: '在途信件', body: '还在路上的信，会显示预计送达时间和倒计时。'),
      (title: '历史信件', body: '已经送达的信，点开就能读到里面的文字和图片。'),
      (title: '写一封信', body: '选择寄送天数，写下想说的话，慢慢寄出去。'),
      (title: '收到信后', body: '信封会变成可拆开状态，拆封时间会被记录下来。'),
    ]);
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_dialog.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:lome/widgets/glass_back_button.dart';
import 'package:lome/widgets/rive_character.dart';
import 'package:lome/widgets/tangyuan_bubble.dart';

/// 组件预览页（/gallery）。新组件先在这里自测，再进业务页面。
class AppGalleryPage extends StatelessWidget {
  const AppGalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('组件预览'),
        centerTitle: true,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppTextStyles.spacingL),
        children: [
          _section('汤圆气泡 · C1（四态 / 用户气泡 / 输入胶囊）', const [_TangyuanExamples()]),
          _section('慢信拆信 · Rive 演示（16 画板可切换）', [
            Text(
              '真按钮驱动 peel / open / pull / reset：揭下封口贴 → 打开信封 → 拉出信纸。'
              '四种封口贴各有揭下性格，四种主题信纸配色可切换。',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 12),
            AppButton(
              label: '打开拆信演示页',
              onPressed: () => Navigator.pushNamed(context, '/letter-demo'),
            ),
          ]),
          _section('虚拟形象 · user1 小海豹（Rive）', [
            Text(
              '点按触发 pet（挥挥手 + 眼睛弯弯笑），按住可看到按压回弹，'
              '左右拖动驱动 drag。呼吸时手臂轻摆、眨眼由 Rive 状态机常驻循环。',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 12),
            Container(
              height: 260,
              alignment: Alignment.bottomCenter,
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A2E),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Semantics(
                  label: 'user1 小海豹虚拟形象',
                  button: true,
                  child: const RiveCharacter(
                    assetPath: 'assets/rive/avatar.riv',
                    stateMachine: 'State Machine 1',
                    artboard: 'Artboard 1',
                    size: 220,
                  ),
                ),
              ),
            ),
          ]),
          _section('按钮 · 样式（AppButton · 液态玻璃）', [
            Text(
              '全库统一皮肤：85% 婴儿蓝细磨砂玻璃 + MD 水波纹。按住挤压更明显、跟手拉伸倾斜，'
              '松手果冻回弹更强；细磨砂颗粒与柔白边在彩色背板上最清楚。',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 12),
            _GlassStage(
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  AppButton(
                    label: '主要操作',
                    onPressed: () => AppToast.info(context, '主要按钮'),
                  ),
                  AppButton(
                    label: '次要操作',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => AppToast.info(context, '次要按钮'),
                  ),
                  AppButton(
                    label: '幽灵按钮',
                    variant: AppButtonVariant.ghost,
                    onPressed: () => AppToast.info(context, '幽灵按钮'),
                  ),
                  AppButton(
                    label: '危险操作',
                    variant: AppButtonVariant.danger,
                    onPressed: () => AppToast.warning(context, '危险按钮'),
                  ),
                ],
              ),
            ),
          ]),
          _section('按钮 · 尺寸与状态（AppButton）', [
            Text(
              '大 / 中 / 小三种尺寸，带禁用与提交中状态；禁用和加载时不响应按拖形变。',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 12),
            _GlassStage(
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AppButton(label: '大号', onPressed: () {}),
                  AppButton(
                    label: '中号',
                    size: AppButtonSize.medium,
                    onPressed: () {},
                  ),
                  AppButton(
                    label: '小号',
                    size: AppButtonSize.small,
                    onPressed: () {},
                  ),
                  AppButton(
                    label: '带图标',
                    icon: Icons.favorite_border_rounded,
                    size: AppButtonSize.medium,
                    onPressed: () {},
                  ),
                  const AppButton(label: '禁用'),
                  AppButton(
                    label: '提交中',
                    loading: true,
                    size: AppButtonSize.medium,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ]),
          _section('液态玻璃返回键 · 手势试装', [
            Text(
              '按住圆形按钮：玻璃变通透、箭头闪白、按钮跟手挤压拉伸；拖着走会轻微倾斜，松手果冻回弹。'
              '形变不改变 48×48 触控区。',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 12),
            _GlassStage(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlassBackButton(
                        onTap: () => AppToast.info(context, '返回键 · 深色箭头'),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '深色箭头',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlassBackButton(
                        iconColor: Colors.white,
                        onTap: () => AppToast.info(context, '返回键 · 白色箭头'),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '白色箭头',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ]),
          _section('轻提示 AppToast', [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                AppButton(
                  label: '信息',
                  size: AppButtonSize.medium,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => AppToast.info(context, '这是一条普通提示'),
                ),
                AppButton(
                  label: '成功',
                  size: AppButtonSize.medium,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => AppToast.success(context, '保存成功'),
                ),
                AppButton(
                  label: '失败',
                  size: AppButtonSize.medium,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => AppToast.error(context, '网络开小差了，请重试'),
                ),
                AppButton(
                  label: '警告',
                  size: AppButtonSize.medium,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => AppToast.warning(context, '还有内容未保存'),
                ),
              ],
            ),
          ]),
          _section('弹窗 AppDialog', [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                AppButton(
                  label: '普通确认',
                  size: AppButtonSize.medium,
                  variant: AppButtonVariant.secondary,
                  onPressed: () async {
                    final ok = await AppDialog.confirm(
                      context,
                      title: '保存修改？',
                      content: '修改会同步给对方。',
                      confirmText: '保存',
                    );
                    if (ok && context.mounted) {
                      AppToast.success(context, '已保存');
                    }
                  },
                ),
                AppButton(
                  label: '危险确认',
                  size: AppButtonSize.medium,
                  variant: AppButtonVariant.danger,
                  onPressed: () async {
                    final ok = await AppDialog.confirm(
                      context,
                      title: '删除这封信？',
                      content: '删除后不可恢复。',
                      confirmText: '删除',
                      destructive: true,
                    );
                    if (ok && context.mounted) {
                      AppToast.success(context, '已删除');
                    }
                  },
                ),
                AppButton(
                  label: '仅告知',
                  size: AppButtonSize.medium,
                  variant: AppButtonVariant.secondary,
                  onPressed:
                      () => AppDialog.alert(
                        context,
                        title: '已发送',
                        content: '对方会在你设定的时间收到这封信。',
                      ),
                ),
              ],
            ),
          ]),
          _section('三态 AppStateView', [
            SizedBox(height: 180, child: AppStateView.loading()),
            SizedBox(
              height: 220,
              child: AppStateView.empty(
                message: '还没有留言\n去写下第一条吧',
                icon: Icons.chat_bubble_outline_rounded,
              ),
            ),
            SizedBox(
              height: 260,
              child: AppStateView.error(
                onRetry: () => AppToast.info(context, '正在重试…'),
              ),
            ),
          ]),
          _section('页头 AppPageHeader（日历同款）', [
            Container(
              padding: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(20),
              ),
              child: AppPageHeader(title: '日历', onBack: () {}, bottomGap: 8),
            ),
          ]),
          _section('卡片 AppCard（玻璃卡）', [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('今日记录', style: AppTextStyles.cardTitle),
                  const SizedBox(height: 8),
                  Text(
                    '白 82% + 圆角 20 + 轻投影，和日历页卡片同一口径。',
                    style: AppTextStyles.body,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              onTap: () => AppToast.info(context, '卡片可点击'),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const Icon(Icons.bar_chart_rounded, color: AppColors.sage),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('可点击卡片 · 周报', style: AppTextStyles.body),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textHint,
                  ),
                ],
              ),
            ),
          ]),
          _section('文字规范 AppTextStyles（字体 / 字色）', [
            _textSpec('heroTitle', 'Lome · 手写大标题', AppTextStyles.heroTitle),
            _textSpec('heroDate', '12 月 25 日 · 手写日期', AppTextStyles.heroDate),
            _textSpec('pageTitle', '页面大标题', AppTextStyles.pageTitle),
            _textSpec('title', '区块标题', AppTextStyles.title),
            _textSpec('dialogTitle', '弹窗标题', AppTextStyles.dialogTitle),
            _textSpec('cardTitle', '卡片标题', AppTextStyles.cardTitle),
            _textSpec('body', '正文：和 TA 的第 100 天', AppTextStyles.body),
            _textSpec('caption', '辅助说明文字', AppTextStyles.caption),
            _textSpec('navLabel', '导航标签', AppTextStyles.navLabel),
            const SizedBox(height: 4),
            Text('字色', style: AppTextStyles.caption),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _inkChip(
                    'textOnDark · 白（主页）',
                    '和 TA 的第 100 天',
                    AppColors.textOnDark,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _inkChip(
                    'textOnDarkWarm · 淡褐（主页）',
                    '干杯 · 抱抱',
                    AppColors.textOnDarkWarm,
                  ),
                ),
              ],
            ),
          ]),
          _section('色板 AppColors（低饱和）', [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _swatch('primary', AppColors.primary),
                _swatch('primarySoft', AppColors.primarySoft),
                _swatch('secondary', AppColors.secondary),
                _swatch('sage', AppColors.sage),
                _swatch('sageSoft', AppColors.sageSoft),
                _swatch('gold', AppColors.gold),
                _swatch('goldSoft', AppColors.goldSoft),
                _swatch('sky', AppColors.sky),
                _swatch('babyBlue', AppColors.babyBlue),
                _swatch('sand', AppColors.sand),
                _swatch('textPrimary', AppColors.textPrimary),
                _swatch('textSecondary', AppColors.textSecondary),
                _swatch('textHint', AppColors.textHint),
                _swatch('success', AppColors.success),
                _swatch('warning', AppColors.warning),
                _swatch('error', AppColors.error),
                _swatch('border', AppColors.border),
              ],
            ),
          ]),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTextStyles.title),
        const SizedBox(height: 12),
        ...children,
        const SizedBox(height: AppTextStyles.spacingXL),
      ],
    );
  }

  Widget _textSpec(String name, String sample, TextStyle style) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: AppTextStyles.caption),
          const SizedBox(height: 4),
          Text(sample, style: style),
        ],
      ),
    );
  }

  Widget _inkChip(String name, String sample, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.homeBackdrop,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sample,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$name\n${_hex(color)}',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textOnDark.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _swatch(String name, Color color) {
    return SizedBox(
      width: 96,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
          ),
          const SizedBox(height: 6),
          Text(name, style: AppTextStyles.caption),
          Text(_hex(color), style: AppTextStyles.caption),
        ],
      ),
    );
  }

  String _hex(Color color) =>
      '#${color.toARGB32().toRadixString(16).toUpperCase().padLeft(8, '0').substring(2)}';
}

class _TangyuanExamples extends StatefulWidget {
  const _TangyuanExamples();

  @override
  State<_TangyuanExamples> createState() => _TangyuanExamplesState();
}

class _TangyuanExamplesState extends State<_TangyuanExamples> {
  static const _frameWidth = 390.0;
  static const _shortReply = '一起读读这一段吧。';
  static const _reply = '这封信里有没有一句话，让你想起了很久以前的事？';
  static const _longReply = '如果能给那时的自己写封信，你最想告诉他哪件小事？';
  static const _demoWait = Duration(milliseconds: 1800);
  static const _replyWait = Duration(milliseconds: 1500);
  static const _historyHeight = 372.0;

  int _count = 0;
  TangyuanBubbleStatus _demo = TangyuanBubbleStatus.idle;
  TangyuanBubbleStatus _retry = TangyuanBubbleStatus.failed;
  Timer? _demoTimer;
  final _pending = <Timer>{};
  final _messages = ScrollController();
  final _turns = <({String user, String? reply})>[
    (user: '我反复读了信里的最后一句。', reply: '再读那句话的时候，你想起了什么？'),
  ];

  Timer _later(Duration delay, VoidCallback update) {
    late final Timer timer;
    timer = Timer(delay, () {
      _pending.remove(timer);
      setState(update);
    });
    _pending.add(timer);
    return timer;
  }

  void _play() {
    setState(() {
      _count++;
      _demo = TangyuanBubbleStatus.thinking;
    });
    _demoTimer = _later(_demoWait, () => _demo = TangyuanBubbleStatus.answered);
  }

  void _reset() {
    _demoTimer?.cancel();
    _pending.remove(_demoTimer);
    setState(() {
      _count = 0;
      _demo = TangyuanBubbleStatus.idle;
    });
  }

  void _tryAgain() {
    if (_retry == TangyuanBubbleStatus.answered) {
      setState(() => _retry = TangyuanBubbleStatus.failed);
      return;
    }
    setState(() => _retry = TangyuanBubbleStatus.thinking);
    _later(_replyWait, () => _retry = TangyuanBubbleStatus.answered);
  }

  void _send(String text) {
    final index = _turns.length;
    setState(() => _turns.add((user: text, reply: null)));
    if (_messages.hasClients) _messages.jumpTo(0);
    _later(_replyWait, () {
      _turns[index] = (user: text, reply: '如果写封回信，你想怎么开头？');
    });
  }

  @override
  void dispose() {
    for (final timer in _pending) {
      timer.cancel();
    }
    _messages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final examples = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _block('A', '四态陈列', _states(), '对照待机呼吸、思考扫光和长短句换行。点失败气泡可以重试。'),
            const SizedBox(height: AppTextStyles.spacingL),
            _block('B', '交互演练', _playground(), '点一下，球会展开成气泡，回复后停住。连点三次只计一次。'),
          ],
        );
        final conversation = SizedBox(
          width: _frameWidth,
          child: _block(
            'C',
            '单人深聊示意',
            _conversation(),
            '试着输入一句话，查看右侧消息和左侧的本地模拟回复。',
          ),
        );
        const gap = AppTextStyles.spacingL;
        if (constraints.maxWidth < 1024) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [examples, const SizedBox(height: gap), conversation],
          );
        }
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: examples),
              const SizedBox(width: gap),
              conversation,
            ],
          ),
        );
      },
    );
  }

  Widget _block(String letter, String title, Widget child, String caption) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: AppTextStyles.spacingL,
              height: AppTextStyles.spacingL,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.babyBlue,
              ),
              child: Text(
                letter,
                style: AppTextStyles.navLabel.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: AppTextStyles.spacingS),
            Text(
              title,
              style: AppTextStyles.navLabel.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTextStyles.spacingS),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppTextStyles.spacingM),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTextStyles.spacingL),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.babyBlue.withValues(alpha: .66),
                AppColors.surfaceSheet,
                AppColors.babyBlue.withValues(alpha: .46),
              ],
            ),
          ),
          child: child,
        ),
        const SizedBox(height: AppTextStyles.spacingS),
        Text(
          caption,
          style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _states() {
    Widget sample(String name, TangyuanBubble bubble) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bubble,
        const SizedBox(height: AppTextStyles.spacingS),
        Text(
          name,
          style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );

    final samples = [
      sample('待机', const TangyuanBubble(status: TangyuanBubbleStatus.idle)),
      sample('思考', const TangyuanBubble(status: TangyuanBubbleStatus.thinking)),
      sample(
        '输出 · 短句',
        const TangyuanBubble(
          status: TangyuanBubbleStatus.answered,
          text: _shortReply,
        ),
      ),
      sample(
        '输出 · 长文',
        const TangyuanBubble(
          status: TangyuanBubbleStatus.answered,
          text: _longReply,
        ),
      ),
      sample(
        switch (_retry) {
          TangyuanBubbleStatus.answered => '重试成功 · 点按还原',
          TangyuanBubbleStatus.thinking => '正在重试',
          _ => '失败',
        },
        TangyuanBubble(
          status: _retry,
          text: _retry == TangyuanBubbleStatus.answered ? '这次听清啦。' : '',
          onTap: _tryAgain,
        ),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Wrap(
            spacing: AppTextStyles.spacingL,
            runSpacing: AppTextStyles.spacingM,
            children: samples,
          );
        }
        // 每一列保留自己的位置，胶囊拉长或重试时不挤动旁边的样例。
        return Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: samples[0]),
                Expanded(flex: 2, child: samples[1]),
                Expanded(flex: 2, child: samples[2]),
              ],
            ),
            const SizedBox(height: AppTextStyles.spacingM),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: samples[3]),
                Expanded(flex: 2, child: samples[4]),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _playground() {
    final bubble = TangyuanBubble(
      status: _demo,
      text: _demo == TangyuanBubbleStatus.answered ? _reply : '',
      onTap: _play,
    );
    final controls = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppTextStyles.spacingS,
      children: [
        Text('点击计数 $_count', style: AppTextStyles.navLabel),
        TextButton.icon(
          onPressed: _reset,
          style: TextButton.styleFrom(foregroundColor: AppColors.textPrimary),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('重置'),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final stage = ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Align(alignment: Alignment.topLeft, child: bubble),
        );
        if (constraints.maxWidth >= 520) {
          return Row(children: [Expanded(child: stage), controls]);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [stage, controls],
        );
      },
    );
  }

  Widget _conversation() {
    return Column(
      children: [
        SizedBox(
          height: _historyHeight,
          child: SingleChildScrollView(
            controller: _messages,
            reverse: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _historyHeight),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (index, turn) in _turns.indexed) ...[
                    UserMessageBubble(text: turn.user),
                    const SizedBox(height: AppTextStyles.spacingM),
                    TangyuanBubble(
                      status:
                          turn.reply == null
                              ? TangyuanBubbleStatus.thinking
                              : TangyuanBubbleStatus.answered,
                      text: turn.reply ?? '',
                      showFootnote: index == _turns.length - 1,
                    ),
                    const SizedBox(height: AppTextStyles.spacingL),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppTextStyles.spacingM),
        TangyuanInputBar(onSend: _send),
      ],
    );
  }
}

/// 试装舞台：液态玻璃要有彩色背板才看得出模糊与高光，
/// 纯色页面上 BackdropFilter 几乎不可见。
class _GlassStage extends StatelessWidget {
  const _GlassStage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.sand, AppColors.sageSoft, AppColors.primarySoft],
          ),
        ),
        child: Stack(
          children: [
            Positioned(left: -30, top: -40, child: _blob(AppColors.sage, 150)),
            Positioned(right: -20, top: -30, child: _blob(AppColors.sky, 130)),
            Positioned(
              left: 90,
              bottom: -60,
              child: _blob(AppColors.primary, 170),
            ),
            Positioned(
              right: 40,
              bottom: -50,
              child: _blob(AppColors.gold, 120),
            ),
            Padding(padding: const EdgeInsets.all(20), child: child),
          ],
        ),
      ),
    );
  }

  Widget _blob(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.7), color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

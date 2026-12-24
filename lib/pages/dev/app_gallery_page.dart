import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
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
          _section('汤圆气泡 · TangyuanBubble', [
            const _GlassStage(child: _TangyuanExamples()),
          ]),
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
  int _taps = 0;
  bool _thinking = false;
  bool _showReply = false;

  Future<void> _previewReply() async {
    setState(() {
      _taps++;
      _thinking = true;
    });
    await Future<void>.delayed(AppMotion.slow * 3);
    if (!mounted) return;
    setState(() {
      _thinking = false;
      _showReply = !_showReply;
    });
  }

  @override
  Widget build(BuildContext context) {
    final label = AppTextStyles.caption.copyWith(color: AppColors.textPrimary);
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppTextStyles.spacingM;
        final width = constraints.maxWidth;
        final itemWidth = width >= 900 ? (width - 2 * gap) / 3 : width;
        Widget example(String title, TangyuanBubble bubble) => SizedBox(
          width: itemWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: label),
              const SizedBox(height: AppTextStyles.spacingS),
              bubble,
            ],
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: gap,
              runSpacing: AppTextStyles.spacingXS,
              children: [
                Text('试着连点三次气泡', style: AppTextStyles.navLabel),
                Text('点击次数：$_taps', style: AppTextStyles.navLabel),
              ],
            ),
            const SizedBox(height: gap),
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                example(
                  '默认',
                  TangyuanBubble(
                    text: _showReply ? '哪句话让你停了下来？' : '一起读读这一段吧',
                    state:
                        _thinking
                            ? TangyuanBubbleState.loading
                            : TangyuanBubbleState.idle,
                    onTap: _previewReply,
                  ),
                ),
                example(
                  '加载中',
                  const TangyuanBubble(
                    text: '',
                    state: TangyuanBubbleState.loading,
                  ),
                ),
                example(
                  '失败',
                  TangyuanBubble(
                    text: '',
                    state: TangyuanBubbleState.failed,
                    onTap: () => setState(() => _taps++),
                  ),
                ),
              ],
            ),
          ],
        );
      },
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

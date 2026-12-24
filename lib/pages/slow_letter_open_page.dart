import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:lome/pages/slow_letter_chat_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:rive/rive.dart' as rive;
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/home_scene_background.dart';

import '../services/slow_letter_api.dart';
import '../utils/letter_appearance.dart';

/// 拆信页：翻盖/后层由 Rive 状态机驱动，真信纸由 Flutter 演出。
///
/// 层级（后 → 前）：翻盖 + 信封后层（Rive）→ 带字真信纸 → 信封前层（前兜 V 形 SVG）。
/// 前层从 `<主题>-打开.svg` 拆出前兜 path，叠在真信纸之上遮住纸根，
/// 使信纸沿真实 V 形信封口自然升起，视觉上夹在前层与后层之间。
/// Rive 状态机为严格链式 `Closed →(peel)→ Peel → Peeled →(open)→ Open → Opened`，
/// 只走到 Opened 即停：Pull 首帧会重置前盖轴与翻盖背，触发时翻盖会突然下弹。
/// Rive 内空白演示纸的填充已置透明；真信纸按 Rive Pull 的原生信纸轴几何
/// 从信封内部抽出，起点藏在前兜之下，终点完全离开信封。
/// 每个 trigger 必须等上一段动画播完再发，否则会被状态机丢弃。
class SlowLetterOpenPage extends StatefulWidget {
  final String letterId;
  final bool received;
  final String letterNo;
  final String recipientLabel;

  /// 可选的信件外观；不传时回退到默认画板，兼容已有调用。
  final Map<String, dynamic>? appearance;

  const SlowLetterOpenPage({
    super.key,
    required this.letterId,
    required this.letterNo,
    this.received = false,
    this.recipientLabel = '你',
    this.appearance,
  });

  @override
  State<SlowLetterOpenPage> createState() => _SlowLetterOpenPageState();
}

class _SlowLetterOpenPageState extends State<SlowLetterOpenPage>
    with SingleTickerProviderStateMixin {
  /// 16 画板 Rive 文件只解析一次，重复进拆信页直接复用，避免反复读盘与解析卡顿。
  static rive.File? _cachedRiveFile;
  rive.RiveWidgetController? _riveController;
  late final AnimationController _paperController;
  late final Animation<double> _paperProgress;
  bool _peelStarted = false;
  bool _paperStarted = false;
  int _stepToken = 0;

  bool _contentLoading = false;
  bool _readInProgress = false;
  bool _readCompleted = false;
  String? _loadError;
  String? _readError;
  String? _attachmentError;
  String _title = '';
  String _content = '';
  String? _viewToken;
  LetterConversation? _thread;
  Uint8List? _attachmentBytes;

  @override
  void initState() {
    super.initState();
    // 与 letter.riv 的 Pull 动画同步：60 帧 @60fps，cubic(.42,0,.58,1)。
    _paperController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _paperProgress = CurvedAnimation(
      parent: _paperController,
      curve: Curves.easeInOut,
    );
    if (kIsWeb) _loadRive();
  }

  /// 加载队友的 16 画板拆信 Rive，按信件外观选画板。
  Future<void> _loadRive() async {
    try {
      final file =
          _cachedRiveFile ??
          await rive.File.asset(
            'assets/rive/letter.riv',
            riveFactory: rive.Factory.rive,
          );
      if (file == null) return;
      _cachedRiveFile = file;
      final style = LetterStyle.parse(widget.appearance);
      final controller = rive.RiveWidgetController(
        file,
        artboardSelector: rive.ArtboardSelector.byName(style.artboard),
        stateMachineSelector: rive.StateMachineSelector.byDefault(),
      );
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _riveController?.dispose();
        _riveController = controller;
        _peelStarted = false;
        _paperStarted = false;
      });
      _paperController.reset();
    } catch (_) {
      // 非 Web 端或动画资源不可用时静默降级为直接阅读，不闪旧效果。
    }
  }

  void _fire(String trigger) {
    final sm = _riveController?.stateMachine;
    // ignore: deprecated_member_use
    sm?.trigger(trigger)?.fire();
  }

  /// 状态机为严格链式，每个 trigger 必须等上一段动画播完再发。
  /// 按 rml 帧长（60fps）留足余量：栗子封口贴 Peel 为 60 帧，其余 36 帧；
  /// Open 48 帧，另有 6 帧过渡；之后 Rive 停在 Opened，不再发 pull。
  Future<void> _chainStep(int token, Duration wait, VoidCallback next) async {
    await Future<void>.delayed(wait);
    if (!mounted || token != _stepToken || _riveController == null) return;
    next();
  }

  /// 点击封口贴：有 Rive 时按 peel → open → 取信 → 真信纸抽出接力；
  /// 无 Rive 时直接取信并抽出，保证读信主流程不受动画影响。
  void _openLetter() {
    if (_peelStarted) return;
    final token = ++_stepToken;
    setState(() {
      _peelStarted = true;
      _loadError = null;
    });
    final controller = _riveController;
    if (controller == null) {
      _loadLetterContent().then((_) {
        if (!mounted || token != _stepToken || _loadError != null) return;
        if (mounted) setState(() => _paperStarted = true);
        _paperController.forward(from: 0);
      });
      return;
    }
    final style = LetterStyle.parse(widget.appearance);
    final peelWait =
        style.seal == '栗子'
            ? const Duration(milliseconds: 1250)
            : const Duration(milliseconds: 900);
    _fire('peel');
    _chainStep(token, peelWait, () {
      _fire('open');
      _chainStep(token, const Duration(milliseconds: 1100), () async {
        await _loadLetterContent();
        if (!mounted || token != _stepToken || _loadError != null) return;
        // 不再触发 Rive pull：Pull 状态首帧会重置前盖轴/翻盖背，导致翻盖突然下弹。
        // Rive 停在 Opened（翻盖已翻开、后层已展平），带字真信纸自己从信封内抽出。
        setState(() => _paperStarted = true);
        _paperController.forward(from: 0);
      });
    });
  }

  /// 正文获取失败后重试，成功后继续抽出真信纸。
  Future<void> _retryLoadAndPull() async {
    final token = ++_stepToken;
    await _loadLetterContent();
    if (!mounted || token != _stepToken || _loadError != null) return;
    setState(() => _paperStarted = true);
    _paperController.forward(from: 0);
  }

  Future<void> _loadLetterContent() async {
    if (_contentLoading) return;
    setState(() {
      _contentLoading = true;
      _loadError = null;
    });

    try {
      final login = AuthService().token;
      final data = await SlowLetterApi.instance.content(widget.letterId);
      final attachment = data['attachment'];
      Uint8List? attachmentBytes;
      String? attachmentError;
      if (attachment is Map && attachment['attachmentId'] != null) {
        try {
          attachmentBytes = await SlowLetterApi.instance.attachment(
            letterId: widget.letterId,
            attachmentId: attachment['attachmentId'].toString(),
          );
        } catch (_) {
          attachmentError = '图片暂时无法显示，信件正文仍可阅读';
        }
      }
      if (!mounted) return;
      setState(() {
        _title = data['title']?.toString() ?? '';
        _content = data['content']?.toString() ?? '';
        _viewToken = data['viewToken']?.toString();
        _attachmentBytes = attachmentBytes;
        _attachmentError = attachmentError;
        _contentLoading = false;
      });
      await _acknowledgeRead();
      // M4.4 上线前只在调试版展示模拟对话，正式包不可进入。
      if (kDebugMode &&
          mounted &&
          widget.received &&
          data['letterId'] == widget.letterId &&
          login != null &&
          AuthService().token == login) {
        final thread = await LetterConversation.open(
          data['relationshipId']?.toString() ?? '',
          widget.letterId,
        );
        if (mounted && AuthService().token == login) {
          setState(() => _thread = thread);
        }
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _contentLoading = false;
        _loadError = error.toString();
      });
    }
  }

  @override
  void dispose() {
    _stepToken++;
    _paperController.dispose();
    _riveController?.dispose();
    super.dispose();
  }

  Future<void> _acknowledgeRead() async {
    var token = _viewToken;
    if (token == null || token.isEmpty || _readInProgress || _readCompleted) {
      return;
    }
    final shouldRefreshToken = _readError != null;
    setState(() {
      _readInProgress = true;
      _readError = null;
    });
    try {
      if (shouldRefreshToken) {
        final refreshed = await SlowLetterApi.instance.content(widget.letterId);
        token = refreshed['viewToken']?.toString() ?? '';
        if (token.isEmpty) {
          if (mounted) {
            setState(() {
              _readCompleted = true;
              _viewToken = null;
            });
          }
          return;
        }
        _viewToken = token;
      }
      await SlowLetterApi.instance.acknowledgeRead(
        letterId: widget.letterId,
        viewToken: token,
      );
      if (!mounted) return;
      setState(() {
        _readCompleted = true;
        _viewToken = null;
      });
    } catch (error) {
      if (mounted) setState(() => _readError = error.toString());
    } finally {
      if (mounted) setState(() => _readInProgress = false);
    }
  }

  /// 带字真信纸：尺寸/圆角与 letter.riv 中的 950×1050 信纸一致，
  /// 抽出时随展开渐进浮现文字，背景不透明覆盖 Rive 的空白演示纸。
  Widget _buildRealPaper(double paperWidth, double paperHeight) {
    final style = LetterStyle.parse(widget.appearance);
    return ClipRRect(
      borderRadius: BorderRadius.circular(paperWidth * (40.0 / 950.0)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          SvgPicture.asset(
            style.paperSvg,
            fit: BoxFit.fill,
            placeholderBuilder:
                (_) => const ColoredBox(color: Color(0xFFFDF9F0)),
          ),
          AnimatedBuilder(
            animation: _paperProgress,
            builder: (context, child) {
              final opacity = ((_paperProgress.value - 0.25) / 0.5).clamp(
                0.0,
                1.0,
              );
              return Opacity(opacity: opacity, child: child);
            },
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                paperWidth * 0.10,
                paperHeight * 0.09,
                paperWidth * 0.10,
                paperHeight * 0.07,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title.isEmpty ? '来信' : _title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize:
                          (paperWidth * 0.052).clamp(15.0, 20.0).toDouble(),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Divider(height: 18, color: AppColors.border),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _content,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              height: 1.7,
                              fontSize:
                                  (paperWidth * 0.040)
                                      .clamp(13.0, 16.0)
                                      .toDouble(),
                            ),
                          ),
                          if (_attachmentBytes != null) ...[
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.memory(
                                _attachmentBytes!,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ],
                          if (_attachmentError != null) ...[
                            const SizedBox(height: AppTextStyles.spacingS),
                            Text(
                              _attachmentError!,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeNight,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const HomeSceneBackground(),
          Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTextStyles.spacingL,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: const AppPageHeader(
                      title: '拆信',
                      bottomGap: AppTextStyles.spacingS,
                    ),
                  ),
                ),
              ),
              Expanded(child: _buildLetterScene()),
              if (_thread != null &&
                  _paperStarted &&
                  _readError == null &&
                  !_readInProgress &&
                  (_viewToken == null || _readCompleted))
                AnimatedBuilder(
                  animation: _paperController,
                  builder:
                      (_, child) =>
                          _paperController.isCompleted
                              ? child!
                              : const SizedBox.shrink(),
                  child: LetterChatInvite(
                    thread: _thread!,
                    letterNo: widget.letterNo,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLetterScene() {
    final errorMessage = _loadError ?? _readError;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final envelopeWidth = math.min(
          width < 600 ? width : 660.0,
          constraints.maxHeight / 0.9,
        );
        final envelopeHeight = envelopeWidth * 0.57;
        final envelopeLeft = (width - envelopeWidth) / 2;
        // 画板 1394×1880 → 屏幕：RiveWidget 宽 envelopeWidth、高 1880/1394 * 宽，bottom=0。
        final boardScale = envelopeWidth / 1394.0;
        final boardTop = constraints.maxHeight - 1880.0 * boardScale;
        final realPaperWidth = 950.0 * boardScale;
        // 信纸加长到接近 A4 比例（950×1350），正文区更舒展。
        final realPaperHeight = 1350.0 * boardScale;

        final riveController = _riveController;
        final style = LetterStyle.parse(widget.appearance);

        return Stack(
          fit: StackFit.expand,
          children: [
            // 底层：翻盖 + 信封后层，由 Rive 状态机演出（停在 Opened）。
            if (riveController != null)
              Positioned(
                left: envelopeLeft,
                width: envelopeWidth,
                bottom: 0,
                height: envelopeWidth * 1.349,
                child: IgnorePointer(
                  child: rive.RiveWidget(
                    controller: riveController,
                    fit: rive.Fit.contain,
                    hitTestBehavior: rive.RiveHitTestBehavior.none,
                  ),
                ),
              ),

            // 中层：带字真信纸，按 Rive Pull 原生曲线从信封内部抽出。
            // 半高 675：起点纸顶画板 y=1190 藏在前兜 V 形凹口（1153）之下，
            // 终点纸顶 -210、纸底 1140 < 1153，整张完整露出不被前兜遮挡。
            if (_paperStarted)
              AnimatedBuilder(
                animation: _paperProgress,
                builder: (context, child) {
                  final t = _paperProgress.value;
                  final scaleY = 0.6667 + (1.0 - 0.6667) * t;
                  final axisY = 1640.0 + (465.0 - 1640.0) * t;
                  return Positioned(
                    left: envelopeLeft + 222.0 * boardScale,
                    top: boardTop + (axisY - 675.0) * boardScale,
                    width: realPaperWidth,
                    height: realPaperHeight,
                    child: Transform.scale(
                      scaleY: scaleY,
                      alignment: Alignment.center,
                      child: child,
                    ),
                  );
                },
                child: _buildRealPaper(realPaperWidth, realPaperHeight),
              ),

            // 顶层：信封前层（前兜 V 形），与打开态 SVG 同坐标系，对齐画板 (0, 588)。
            // 用真实 V 形遮住纸根，信纸沿信封口自然升起，视觉上夹在前层与后层之间。
            if (riveController != null && _paperStarted)
              Positioned(
                left: envelopeLeft,
                top: boardTop + 588.0 * boardScale,
                width: envelopeWidth,
                height: 1291.0 * boardScale,
                child: IgnorePointer(
                  child: SvgPicture.asset(
                    style.frontLayerSvg,
                    fit: BoxFit.fill,
                  ),
                ),
              ),

            // 信封点击热区：只对封口贴区域响应，触发 peel。
            if (!_peelStarted)
              Positioned(
                left: envelopeLeft + (envelopeWidth - envelopeWidth * 0.28) / 2,
                width: envelopeWidth * 0.28,
                bottom: envelopeHeight * 0.18,
                height: envelopeHeight * 0.24,
                child: Semantics(
                  label: '拆开信封',
                  button: true,
                  child: GestureDetector(
                    onTap: _openLetter,
                    behavior: HitTestBehavior.opaque,
                  ),
                ),
              ),

            if (_contentLoading || _readInProgress)
              AppStateView.loading(
                message: _contentLoading ? '正在获取信件…' : '正在确认已读…',
              ),
            if (errorMessage != null && !_contentLoading && !_readInProgress)
              Positioned(
                left: AppTextStyles.spacingXL,
                right: AppTextStyles.spacingXL,
                top: AppTextStyles.spacingM,
                bottom: AppTextStyles.spacingM,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: AppCard(
                        color: AppColors.surfaceSheet,
                        padding: EdgeInsets.zero,
                        child: AppStateView.error(
                          message: errorMessage,
                          retryText: _loadError != null ? '重试获取信件' : '重试确认已读',
                          onRetry:
                              _loadError != null
                                  ? _retryLoadAndPull
                                  : _acknowledgeRead,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

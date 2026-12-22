import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:rive/rive.dart' as rive;

/// 慢信拆信 Rive 演示页（gallery 入口 /letter-demo）。
///
/// 用 Flutter 真按钮驱动 `assets/rive/letter.riv` 的四个 trigger
/// （peel / open / pull / reset），Rive 只负责演；16 个画板
/// （4 主题 × 4 封口贴）可切换。拆信页正式接线前的可交互验收台。
class LetterRiveDemoPage extends StatefulWidget {
  const LetterRiveDemoPage({super.key});

  @override
  State<LetterRiveDemoPage> createState() => _LetterRiveDemoPageState();
}

class _LetterRiveDemoPageState extends State<LetterRiveDemoPage> {
  static const _themes = ['日子沉淀', '寸不已', '哲思', '星星日'];
  static const _seals = ['小火苗', '四叶草', '栗子', '糖屑纸杯蛋糕'];

  String _theme = '寸不已';
  String _seal = '糖屑纸杯蛋糕';

  rive.File? _file;
  rive.RiveWidgetController? _controller;
  String _lastAction = '未触发';
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final file =
          _file ??
          await rive.File.asset(
            'assets/rive/letter.riv',
            riveFactory: rive.Factory.rive,
          );
      if (file == null) {
        setState(() => _loadError = 'letter.riv 资源不存在');
        return;
      }
      final controller = rive.RiveWidgetController(
        file,
        artboardSelector: rive.ArtboardSelector.byName('$_theme-$_seal'),
        stateMachineSelector: rive.StateMachineSelector.byDefault(),
      );
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _file = file;
        _controller?.dispose();
        _controller = controller;
        _loadError = null;
        _lastAction = '未触发';
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = '加载失败: $e');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _file?.dispose();
    super.dispose();
  }

  void _fire(String trigger, String label) {
    final sm = _controller?.stateMachine;
    if (sm == null) return;
    // ignore: deprecated_member_use
    sm.trigger(trigger)?.fire();
    setState(() => _lastAction = label);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('慢信拆信 · Rive 演示'),
        centerTitle: true,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppTextStyles.spacingL),
        children: [
          Text(
            '按钮顺序即拆信流程：揭下封口贴 → 打开信封 → 拉出信纸；重置随时回到合上。'
            '揭下性格按封口贴不同：火焰晃动飞走（半透明）、四叶草旋转飞走、'
            '栗子晃两下再飞走、蛋糕被咬两口消失。',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _theme,
                  decoration: const InputDecoration(labelText: '主题信纸'),
                  items: [
                    for (final t in _themes)
                      DropdownMenuItem(value: t, child: Text(t)),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _theme = v);
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _seal,
                  decoration: const InputDecoration(labelText: '封口贴'),
                  items: [
                    for (final s in _seals)
                      DropdownMenuItem(value: s, child: Text(s)),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _seal = v);
                    _load();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 520,
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A2E),
              borderRadius: BorderRadius.circular(20),
            ),
            child: _buildStage(),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              AppButton(
                label: '1 揭下',
                onPressed:
                    _controller == null
                        ? null
                        : () => _fire('peel', 'peel · 揭下封口贴'),
              ),
              AppButton(
                label: '2 打开',
                variant: AppButtonVariant.secondary,
                onPressed:
                    _controller == null
                        ? null
                        : () => _fire('open', 'open · 打开信封'),
              ),
              AppButton(
                label: '3 拉出',
                variant: AppButtonVariant.secondary,
                onPressed:
                    _controller == null
                        ? null
                        : () => _fire('pull', 'pull · 拉出信纸'),
              ),
              AppButton(
                label: '重置',
                variant: AppButtonVariant.ghost,
                onPressed:
                    _controller == null
                        ? null
                        : () => _fire('reset', 'reset · 回到合上'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '画板：$_theme-$_seal　|　最近触发：$_lastAction'
            '${_loadError == null ? '' : '　|　$_loadError'}',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  Widget _buildStage() {
    final controller = _controller;
    if (controller == null) {
      return Center(
        child: Text(
          _loadError ?? '加载中…',
          style: AppTextStyles.caption.copyWith(color: Colors.white70),
        ),
      );
    }
    // Web 上 RiveWidget 的 PlatformView 会抢手势：整棵子树移出命中测试，
    // 交互唯一来源是下面的 Flutter 按钮（与 rive_character 同一口径）。
    return IgnorePointer(
      child: rive.RiveWidget(
        controller: controller,
        fit: rive.Fit.contain,
        hitTestBehavior: rive.RiveHitTestBehavior.none,
      ),
    );
  }
}

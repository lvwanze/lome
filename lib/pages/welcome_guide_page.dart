import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:lome/pages/home_page.dart';
import 'package:lome/pages/bind_success_page.dart';

class WelcomeGuidePage extends StatefulWidget {
  const WelcomeGuidePage({super.key});

  @override
  State<WelcomeGuidePage> createState() => _WelcomeGuidePageState();
}

class _WelcomeGuidePageState extends State<WelcomeGuidePage> {
  final PageController _pageController = PageController();
  bool _isGenerating = false;
  String _generatedCode = '';

  // 输入绑定码相关
  bool _isSearchMode = false;
  final TextEditingController _bindCodeController = TextEditingController();
  bool _isBinding = false;

  // 动画步数控制
  int _animationStep = 0;

  // 发起方等待结果：生成代号后轮询绑定状态，TA 输入代号即跳到绑定成功页
  Timer? _bindPoller;
  bool _isPolling = false;

  final List<GuidePageData> _pages = const [
    GuidePageData(
      title: '欢迎来到 LOME',
      subtitle: '你和TA的专属空间',
      showCodeSection: false,
      showStartButton: false,
    ),
    GuidePageData(
      title: '邀请TA',
      subtitle: '一起加入',
      description: '与你喜欢的人，共同开启这段旅程',
      showCodeSection: true,
      showStartButton: false,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _startAnimations();
  }

  void _startAnimations() async {
    setState(() => _animationStep = 0);
    await Future.delayed(AppMotion.fast);
    if (!mounted) return;

    setState(() => _animationStep = 1);
    await Future.delayed(AppMotion.slow + AppMotion.medium);
    if (!mounted) return;

    setState(() => _animationStep = 2);
    await Future.delayed(AppMotion.slow + AppMotion.medium);
    if (!mounted) return;

    setState(() => _animationStep = 3);
  }

  @override
  void dispose() {
    _bindPoller?.cancel();
    _bindCodeController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        scrollBehavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
          },
        ),
        onPageChanged: (index) {
          setState(() {
            if (index != 1) {
              _isSearchMode = false;
              _bindCodeController.clear();
            }
            if (index == 0) {
              _startAnimations();
            }
          });
        },
        children:
            _pages.asMap().entries.map((entry) {
              final index = entry.key;
              final data = entry.value;
              return _buildPage(data, index);
            }).toList(),
      ),
    );
  }

  Widget _buildPage(GuidePageData data, int index) {
    final bgImage = 'assets/images/welcome_bg_${index + 1}.png';

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(bgImage),
          fit: BoxFit.cover,
          // 修复：原代码在这里使用了未定义的 imageAlignment
          // 通常背景图居中对齐即可，如果需要特殊对齐，请改为 Alignment.topCenter 等
          alignment: Alignment.center,
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // ===== 顶部：跳过按钮 =====
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTextStyles.spacingL,
                vertical: AppTextStyles.spacingS,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (_) => const HomePage()),
                      );
                    },
                    child: Text(
                      '跳过',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white.withOpacity(0.6),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (data.showCodeSection)
                      _buildGlassCard(
                        child: Column(
                          children: [
                            Text(
                              '邀请TA',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withOpacity(0.9),
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '一起加入',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              data.subtitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.white.withOpacity(0.7),
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 28),
                            _buildCodeSection(),
                          ],
                        ),
                      )
                    else
                      _buildAnimatedWelcomeContent(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(36),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.04),
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: Colors.white.withOpacity(0.08), width: 1),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildAnimatedWelcomeContent() {
    return Column(
      children: [
        if (_animationStep >= 1)
          TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOut,
            tween: Tween(begin: 0, end: 1),
            builder: (context, value, child) {
              return Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 50 * (1 - value)),
                  child: child,
                ),
              );
            },
            child: Column(
              children: [
                Text(
                  '欢迎来到LOME',
                  style: TextStyle(
                    fontSize: 60,
                    fontWeight: FontWeight.w300,
                    letterSpacing: 4,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: 40,
                  height: 2,
                  color: Colors.white.withOpacity(0.25),
                ),
              ],
            ),
          ),
        if (_animationStep >= 1) const SizedBox(height: 16),
        if (_animationStep >= 2)
          TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOut,
            tween: Tween(begin: 0, end: 1),
            builder: (context, value, child) {
              return Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 30 * (1 - value)),
                  child: child,
                ),
              );
            },
            child: const Text(
              '柔软 · 看见 · 成长',
              style: TextStyle(
                fontSize: 20,
                color: Colors.white,
                letterSpacing: 4,
              ),
            ),
          ),
        if (_animationStep >= 2) const SizedBox(height: 12),
        if (_animationStep >= 3)
          TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOut,
            tween: Tween(begin: 0, end: 1),
            builder: (context, value, child) {
              return Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 25 * (1 - value)),
                  child: child,
                ),
              );
            },
            child: const Text(
              '你们的专属空间',
              style: TextStyle(
                fontSize: 15,
                color: Colors.white70,
                letterSpacing: 2,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCodeSection() {
    return Column(
      children: [
        if (_isSearchMode) ...[
          _buildSearchInput(),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () {
                  setState(() {
                    _isSearchMode = false;
                    _bindCodeController.clear();
                  });
                },
                child: Text(
                  '返回',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ] else if (_generatedCode.isNotEmpty) ...[
          _buildCodeDisplay(),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () {
              _stopPolling();
              setState(() {
                _generatedCode = '';
              });
            },
            child: Text(
              '重新生成',
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 14,
              ),
            ),
          ),
        ] else ...[
          _buildGenerateButton(),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 1,
                  color: Colors.white.withOpacity(0.12),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '或',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.25),
                  ),
                ),
              ),
              Expanded(
                child: Container(
                  height: 1,
                  color: Colors.white.withOpacity(0.12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildSearchButton(),
        ],
      ],
    );
  }

  Widget _buildGenerateButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white.withOpacity(0.12),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(32),
          ),
          side: BorderSide(color: Colors.white.withOpacity(0.20), width: 1.5),
          elevation: 0,
        ),
        onPressed: _isGenerating ? null : _generateBindCode,
        child: Text(
          _isGenerating ? '生成中...' : '出示代号',
          style: TextStyle(
            fontSize: 18,
            color: Colors.white.withOpacity(0.95),
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white.withOpacity(0.06),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(32),
          ),
          side: BorderSide(color: Colors.white.withOpacity(0.12), width: 1.5),
          elevation: 0,
        ),
        onPressed: () {
          setState(() {
            _isSearchMode = true;
          });
        },
        child: Text(
          '查找代号',
          style: TextStyle(
            fontSize: 18,
            color: Colors.white.withOpacity(0.95),
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }

  Widget _buildCodeDisplay() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.15), width: 1),
      ),
      child: Column(
        children: [
          Text(
            '你的代号',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.5),
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _generatedCode,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 8,
                ),
              ),
              const SizedBox(width: 16),
              GestureDetector(
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: _generatedCode));
                  if (mounted) {
                    AppToast.success(context, '代号已复制');
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.12),
                      width: 0.5,
                    ),
                  ),
                  child: Text(
                    '复制',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.8),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '有效期 10 分钟',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.25),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchInput() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.white.withOpacity(0.12), width: 1.5),
      ),
      child: Row(
        children: [
          const SizedBox(width: 16),
          Icon(Icons.search, color: Colors.white.withOpacity(0.5), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _bindCodeController,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(
                fontSize: 18,
                color: Colors.white,
                letterSpacing: 4,
              ),
              decoration: InputDecoration(
                hintText: '请输入6位代号',
                hintStyle: TextStyle(
                  color: Colors.white.withOpacity(0.25),
                  fontSize: 14,
                  letterSpacing: 1,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (_bindCodeController.text.length == 6)
            GestureDetector(
              onTap: _isBinding ? null : _submitBindCode,
              child: Container(
                margin: const EdgeInsets.all(4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(32),
                ),
                child:
                    _isBinding
                        ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white70,
                          ),
                        )
                        : Text(
                          '绑定',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 14,
                            letterSpacing: 1,
                          ),
                        ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  // ============ 发起方等待绑定结果 ============
  // 现有契约里没有推送 / WebSocket，绑定结果只能靠用户信息接口（userInfoEndpoint）轮询感知；
  // 这里每 3 秒查一次，一旦后端返回已绑定就直接进入绑定成功页，
  // 双方看到的是同一个成功页（OWNERS 第 5 条）。
  static const Duration _pollInterval = Duration(seconds: 3);

  /// 代号有效期 10 分钟，轮询到点就停，不一直敲后端。
  static const int _pollMaxTicks = 200;
  int _pollTicks = 0;

  void _startPolling() {
    if (_isPolling) return;
    _isPolling = true;
    _pollTicks = 0;
    _bindPoller = Timer.periodic(_pollInterval, (_) => _checkBound());
  }

  void _stopPolling() {
    _isPolling = false;
    _pollTicks = 0;
    _bindPoller?.cancel();
    _bindPoller = null;
  }

  Future<void> _checkBound() async {
    if (!mounted) {
      _stopPolling();
      return;
    }
    try {
      final user = await AuthService().getUserInfo();
      if (!mounted) return;
      if (!user.isBound) {
        if (++_pollTicks >= _pollMaxTicks) {
          _stopPolling();
          AppToast.info(context, '代号已经过期，重新生成一个再发给 TA');
        }
        return;
      }
      _stopPolling();
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (_) => BindSuccessPage(
                partnerNickname: user.partnerNickname ?? 'TA',
              ),
        ),
      );
    } catch (_) {
      // 轮询失败不打扰用户，下一个周期继续；Token 失效由 AuthService 处理。
    }
  }

  Future<void> _generateBindCode() async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);
    try {
      final code = await AuthService().generateBindCode();
      if (mounted) {
        setState(() {
          _generatedCode = code;
          _isGenerating = false;
        });
        AppToast.success(context, '代号已生成，发给 TA 即可');
        _startPolling();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isGenerating = false);
        AppToast.error(context, '代号生成失败，稍后再试');
      }
    }
  }

  Future<void> _submitBindCode() async {
    if (_isBinding) return;

    final code = _bindCodeController.text.trim().toUpperCase();
    if (code.length != 6) {
      AppToast.warning(context, '代号是 6 位，检查一下输入');
      return;
    }
    setState(() => _isBinding = true);
    try {
      final result = await AuthService().useBindCode(code);
      if (!mounted) return;

      // 修复：原代码在这里直接 pushReplacement，导致 ProfilePage 的 _goToBind 等不到返回值。
      // 这里先 pop 回 ProfilePage，带上成功数据，由父页面去处理跳转 BindSuccessPage。
      Navigator.pop(context, {
        'success': true,
        'partnerNickname': result['partnerNickname'] ?? 'TA',
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isBinding = false);
        AppToast.error(context, '绑定没成功：$e');
      }
    }
  }
}

class GuidePageData {
  final String title;
  final String subtitle;
  final String description;
  final bool showCodeSection;
  final bool showStartButton;

  const GuidePageData({
    required this.title,
    required this.subtitle,
    this.description = '',
    this.showCodeSection = false,
    this.showStartButton = false,
  });
}

import 'package:flutter/material.dart';
import 'package:lome/models/user_model.dart';
import 'package:lome/pages/bind_success_page.dart';
import 'package:lome/pages/login_page.dart';
import 'package:lome/pages/welcome_guide_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_dialog.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 个人信息页。
///
/// 归属说明：本页只调用 `AuthService` / `ApiService` 已有方法，
/// 不新增接口、不改共享文件；绑定日期暂存端侧（见 _resolve 注释）。
class ProfilePage extends StatefulWidget {
  final bool isBound;

  const ProfilePage({super.key, required this.isBound});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  /// 与日历页 / 周报页共用的键：值为 ISO8601，可被 DateTime.parse 直接解析。
  static const String _kBindDate = 'bind_date';
  static const String _kPartnerName = 'partner_name';
  static const double _avatarSize = 132;

  User? _user;
  bool _isBound = false;
  bool _isLoading = true;
  String? _loadError;
  DateTime? _bindDate;

  bool _isUnbinding = false;
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    _isBound = widget.isBound;
    _load();
  }

  // ============ 数据加载 ============
  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final user = await AuthService().getUserInfo();
      final prefs = await SharedPreferences.getInstance();
      final bindDate = await _resolveBindDate(user, prefs);
      if (!mounted) return;
      setState(() {
        _user = user;
        _isBound = user.isBound;
        _bindDate = bindDate;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = '没能读到你的信息，检查一下网络再试';
      });
    }
  }

  /// 已绑定但没有本地日期（历史数据、或对方那端先完成绑定）时，
  /// 以当前时间补记，保证日历 / 周报的「在一起第 N 天」不再归零。
  /// 服务端 bindTime 字段上线后（见契约变更提案）这里改为读接口值。
  Future<DateTime?> _resolveBindDate(User user, SharedPreferences prefs) async {
    if (!user.isBound) return null;
    var raw = prefs.getString(_kBindDate);
    if (raw == null) {
      raw = DateTime.now().toIso8601String();
      await prefs.setString(_kBindDate, raw);
      await prefs.setString(_kPartnerName, user.partnerNickname ?? 'TA');
    }
    return DateTime.tryParse(raw);
  }

  // ============ 绑定 / 解绑 ============
  Future<void> _goToBind() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeGuidePage()),
    );
    if (result?['success'] != true) return;

    // 绑定成功页由本页统一push，双方看到的都是同一个「绑定成功」页面。
    await _load();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => BindSuccessPage(
              partnerNickname: result?['partnerNickname'] ?? 'TA',
            ),
      ),
    );
    await _load();
  }

  /// 解绑设两道确认：弹窗不可点外部关闭，第二道明确写出「不可撤销」。
  Future<void> _unbind() async {
    if (_isUnbinding) return;

    final first = await AppDialog.confirm(
      context,
      title: '解除绑定',
      content: '解绑后你们的专属空间会断开，各自写下的记录仍然留在自己的账号里。',
      confirmText: '继续',
      cancelText: '再想想',
      destructive: true,
      barrierDismissible: false,
    );
    if (!first || !mounted) return;

    final second = await AppDialog.confirm(
      context,
      title: '确认解除绑定？',
      content: '这一步不可撤销，对方之前生成的代号也会一起失效。',
      confirmText: '我确认解除',
      cancelText: '不解除',
      destructive: true,
      barrierDismissible: false,
    );
    if (!second || !mounted) return;

    setState(() => _isUnbinding = true);
    try {
      await AuthService().unbind();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kBindDate);
      await prefs.remove(_kPartnerName);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      AppToast.success(context, '已解除绑定');
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isUnbinding = false);
      AppToast.error(context, '解绑没成功，稍后再试');
    }
  }

  // ============ 退出登录 ============
  Future<void> _logout() async {
    if (_isLoggingOut) return;
    final confirmed = await AppDialog.confirm(
      context,
      title: '退出登录',
      content: '退出后需要重新输入手机号和验证码才能回来。',
      confirmText: '退出登录',
      cancelText: '取消',
      destructive: true,
      barrierDismissible: false,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isLoggingOut = true);
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  // ============ 展示 ============
  String get _bindDateText {
    final date = _bindDate;
    if (!_isBound || date == null) return '待绑定';
    final days = DateTime.now().difference(date).inDays + 1;
    return '${date.year}年${date.month}月${date.day}日 · 第 $days 天';
  }

  Widget _avatarBlock() {
    return Container(
      width: _avatarSize,
      height: _avatarSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface,
        border: Border.all(color: AppColors.border, width: 2),
        boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 8)],
      ),
      clipBehavior: Clip.antiAlias,
      child: _avatarPlaceholder(),
    );
  }

  Widget _avatarPlaceholder() {
    return const Center(
      child: Icon(
        Icons.person_outline_rounded,
        size: 56,
        color: AppColors.textHint,
      ),
    );
  }

  Widget _infoRow({required String title, required String value}) {
    return AppCard(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTextStyles.spacingM,
        vertical: AppTextStyles.spacingM,
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppTextStyles.cardTitle)),
          Text(value, style: AppTextStyles.body),
        ],
      ),
    );
  }

  Widget _actionRow({
    required String title,
    required VoidCallback onTap,
    String value = '',
    bool danger = false,
    bool loading = false,
  }) {
    return AppCard(
      color: AppColors.surface,
      onTap: loading ? null : onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTextStyles.spacingM,
        vertical: AppTextStyles.spacingM,
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppTextStyles.cardTitle)),
          if (value.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: AppTextStyles.spacingS),
              child: Text(
                value,
                style: AppTextStyles.body.copyWith(
                  color: danger ? AppColors.error : AppColors.textSecondary,
                ),
              ),
            ),
          if (loading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.secondary,
              ),
            )
          else
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textHint,
              size: 20,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/Profile_bg.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTextStyles.spacingM,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppPageHeader(title: '个人信息'),
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(AppTextStyles.spacingXL),
                    child: AppStateView.loading(),
                  )
                else if (_loadError != null)
                  Padding(
                    padding: const EdgeInsets.all(AppTextStyles.spacingXL),
                    child: AppStateView.error(
                      message: _loadError,
                      onRetry: _load,
                    ),
                  )
                else
                  Column(
                    children: [
                      _avatarBlock(),
                      const SizedBox(height: AppTextStyles.spacingS),
                      Text(
                        _user?.nickname ?? '未命名',
                        style: AppTextStyles.title.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppTextStyles.spacingS),
                      _statusChip(),
                      const SizedBox(height: AppTextStyles.spacingL),
                      AppCard(
                        color: AppColors.surfaceSheet,
                        padding: const EdgeInsets.all(AppTextStyles.spacingS),
                        child: Column(
                          children: [
                            _actionRow(
                              title: '伴侣名称',
                              value:
                                  _isBound
                                      ? (_user?.partnerNickname ?? '未知')
                                      : '还没绑定',
                              onTap: _isBound ? _showPartner : _goToBind,
                            ),
                            const SizedBox(height: AppTextStyles.spacingS),
                            _infoRow(title: '绑定日期', value: _bindDateText),
                            const SizedBox(height: AppTextStyles.spacingS),
                            _actionRow(
                              title: _isBound ? '解除绑定' : '前往绑定',
                              onTap: _isBound ? _unbind : _goToBind,
                              danger: _isBound,
                              loading: _isUnbinding,
                            ),
                            const SizedBox(height: AppTextStyles.spacingS),
                            _actionRow(
                              title: '退出登录',
                              onTap: _logout,
                              danger: true,
                              loading: _isLoggingOut,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: AppTextStyles.spacingL),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPartner() {
    AppDialog.alert(
      context,
      title: _user?.partnerNickname ?? 'TA',
      content: '绑定日期：${_bindDateText}\n你们写下的留言、记录和信都留在这个空间里。',
      confirmText: '知道了',
    );
  }

  Widget _statusChip() {
    final bound = _isBound;
    return AnimatedContainer(
      duration: AppMotion.base,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTextStyles.spacingM,
        vertical: AppTextStyles.spacingXS + 2,
      ),
      decoration: BoxDecoration(
        color: bound ? AppColors.successSoft : AppColors.errorSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: bound ? AppColors.success : AppColors.error,
          width: 1,
        ),
      ),
      child: Text(
        bound ? '已绑定' : '未绑定',
        style: AppTextStyles.navLabel.copyWith(
          color: bound ? AppColors.success : AppColors.error,
        ),
      ),
    );
  }
}

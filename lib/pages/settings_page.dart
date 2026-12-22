import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lome/models/user_model.dart';
import 'package:lome/pages/login_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_dialog.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:lome/widgets/home_scene_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 设置页。
///
/// 设计原则：每一项都真实生效，点了一定有反馈，不留占位提示。
/// 当前 5 个分区全部为端侧能力（本地持久化），不调用任何后端接口，
/// 因此不需要改 docs/api-contract.md。
/// 偏好键名暂以本文件私有常量维护，后续请队长收拢到 AppConstants。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  // ===== 本地偏好键（端侧设置，不涉及身份字段） =====
  static const String _kNotifyMessage = 'settings_notify_message';
  static const String _kNotifyLetter = 'settings_notify_letter';
  static const String _kNotifyImportantDay = 'settings_notify_important_day';
  static const String _kAiRelationInsight = 'settings_ai_relation_insight';
  static const String _kAiRewrite = 'settings_ai_rewrite_suggestion';

  static const String _appVersion = 'v1.0.0';
  static const String _feedbackEntry = 'github.com/lvwanze/lome';

  bool _sheetOpen = false;
  bool _isLeaving = false;
  User? _user;

  final Map<String, bool> _flags = {
    _kNotifyMessage: true,
    _kNotifyLetter: true,
    _kNotifyImportantDay: true,
    _kAiRelationInsight: false,
    _kAiRewrite: false,
  };

  @override
  void initState() {
    super.initState();
    _loadFlags();
    _loadUser();
  }

  Future<void> _loadFlags() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      for (final key in _flags.keys) {
        _flags[key] = prefs.getBool(key) ?? _flags[key]!;
      }
    });
  }

  Future<void> _loadUser() async {
    final user = await AuthService().getCurrentUser();
    if (!mounted) return;
    setState(() => _user = user);
  }

  Future<void> _setFlag(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    if (!mounted) return;
    setState(() => _flags[key] = value);
  }

  // ===== 底部弹层：同一时刻只允许一个 =====
  Future<void> _openSheet({
    required String title,
    required List<Widget> children,
  }) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (sheetContext) => _SettingsSheet(title: title, children: children),
    );
    _sheetOpen = false;
  }

  // ===== 分区列表项 =====
  Widget _tile({
    required String title,
    String trailing = '',
    required VoidCallback onTap,
  }) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTextStyles.spacingM,
        vertical: AppTextStyles.spacingM,
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppTextStyles.cardTitle)),
          if (trailing.isNotEmpty)
            Flexible(
              child: Text(
                trailing,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body,
              ),
            ),
          const SizedBox(width: AppTextStyles.spacingS),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textHint,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _switchRow({
    required String label,
    required String description,
    required String key,
  }) {
    return _PrefToggle(
      label: label,
      description: description,
      value: _flags[key] ?? false,
      onChanged: (next) => _setFlag(key, next),
    );
  }

  // ===== 账号与安全 =====
  String get _maskedPhone {
    final phone = _user?.phone ?? '';
    if (phone.length < 7) return phone.isEmpty ? '未获取' : phone;
    return '${phone.substring(0, 3)}****${phone.substring(phone.length - 4)}';
  }

  Future<void> _logout() async {
    if (_isLeaving) return;
    final confirmed = await AppDialog.confirm(
      context,
      title: '退出登录',
      content: '退出后需要重新输入手机号和验证码才能回到你们的专属空间。',
      confirmText: '退出登录',
      cancelText: '取消',
      destructive: true,
      barrierDismissible: false,
    );
    if (!confirmed) return;

    _isLeaving = true;
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  Future<void> _copyFeedback() async {
    await Clipboard.setData(const ClipboardData(text: _feedbackEntry));
    if (!mounted) return;
    AppToast.success(context, '已复制反馈地址：$_feedbackEntry');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.homeNight,
      body: Stack(
        children: [
          // 背景：与主页场景共用的夜色背景层。
          const HomeSceneBackground(),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTextStyles.spacingM,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppPageHeader(title: '设置'),
                  AppCard(
                    color: AppColors.surfaceSheet,
                    padding: const EdgeInsets.all(AppTextStyles.spacingM),
                    child: Column(
                      children: [
                        _tile(
                          title: '消息通知',
                          trailing: _notifySummary,
                          onTap:
                              () => _openSheet(
                                title: '消息通知',
                                children: [
                                  _sheetNote(
                                    '这里控制的是提醒行为，关闭后消息仍在应用里，'
                                    '不会丢，也不会提醒你。',
                                  ),
                                  _switchRow(
                                    label: '留言提醒',
                                    description: '对方写下新留言时提示我',
                                    key: _kNotifyMessage,
                                  ),
                                  _switchRow(
                                    label: '慢信送达提醒',
                                    description: '约定时间的信到达时提示我',
                                    key: _kNotifyLetter,
                                  ),
                                  _switchRow(
                                    label: '重要日提醒',
                                    description: '纪念日、生日临近前一天提示我',
                                    key: _kNotifyImportantDay,
                                  ),
                                ],
                              ),
                        ),
                        const SizedBox(height: AppTextStyles.spacingS),
                        _tile(
                          title: '隐私与 AI 授权',
                          trailing: _aiSummary,
                          onTap:
                              () => _openSheet(
                                title: '隐私与 AI 授权',
                                children: [
                                  _sheetNote(
                                    '默认全部关闭。未开启时，任何内容都不会被解析；'
                                    '你的留言、信件和记录只在你们两个人之间可见。',
                                  ),
                                  _switchRow(
                                    label: '允许整理我们的关系记录',
                                    description: '按你们的互动生成周报与建议',
                                    key: _kAiRelationInsight,
                                  ),
                                  _switchRow(
                                    label: '允许提供表达建议',
                                    description: '写下容易误解的措辞时给一个温和版本',
                                    key: _kAiRewrite,
                                  ),
                                  _sheetDivider(),
                                  _sheetSection('我们怎么保护这些内容'),
                                  _sheetBullet('身份由登录令牌校验，服务端按双人范围隔离数据'),
                                  _sheetBullet('信件正文与草稿加密存储，寄出后不可修改'),
                                  _sheetBullet('内容审核为机器初筛 + 人工复核，可随时举报'),
                                ],
                              ),
                        ),
                        const SizedBox(height: AppTextStyles.spacingS),
                        _tile(
                          title: '账号与安全',
                          trailing: _maskedPhone,
                          onTap:
                              () => _openSheet(
                                title: '账号与安全',
                                children: [
                                  _sheetSection('当前账号'),
                                  _sheetInfo('手机号', _maskedPhone),
                                  _sheetInfo('昵称', _user?.nickname ?? '未命名'),
                                  _sheetInfo(
                                    '绑定状态',
                                    (_user?.isBound ?? false) ? '已绑定' : '未绑定',
                                  ),
                                  _sheetDivider(),
                                  _sheetNote('解除绑定在「个人信息」页操作，那里会要求你确认两次。'),
                                  _sheetDivider(),
                                  AppButton(
                                    label: '退出登录',
                                    variant: AppButtonVariant.danger,
                                    expand: true,
                                    onPressed: _logout,
                                  ),
                                ],
                              ),
                        ),
                        const SizedBox(height: AppTextStyles.spacingS),
                        _tile(
                          title: '帮助与反馈',
                          onTap:
                              () => _openSheet(
                                title: '帮助与反馈',
                                children: [
                                  _sheetSection('怎么用起来最顺'),
                                  _sheetBullet(
                                    '留言板：随手写下图文，不需要立刻回复，'
                                    '对方读完会留下已读记录',
                                  ),
                                  _sheetBullet(
                                    '日历：为具体的一天加记录、加规划、标重要日，'
                                    '月末回看你们在一起的天数',
                                  ),
                                  _sheetBullet(
                                    '慢信：写一封长信，把送达时间交给未来，'
                                    '到点由对方亲手拆开',
                                  ),
                                  _sheetBullet(
                                    '绑定：在「个人信息」里生成代号，'
                                    '对方输入即可共用同一个空间',
                                  ),
                                  _sheetDivider(),
                                  _sheetSection('常见问题'),
                                  _sheetBullet(
                                    '代号输进去提示已过期：让对方重新生成一个，'
                                    '代号只有 10 分钟有效',
                                  ),
                                  _sheetBullet(
                                    '看不到对方的内容：确认你们绑定的是同一个关系，'
                                    '解绑后历史内容留在各自账号里',
                                  ),
                                  _sheetDivider(),
                                  _sheetSection('反馈通道'),
                                  _sheetNote(
                                    '项目仍在迭代，问题和想法提到仓库 issues，'
                                    '我们会逐条看。',
                                  ),
                                  AppButton(
                                    label: '复制反馈地址',
                                    variant: AppButtonVariant.secondary,
                                    size: AppButtonSize.medium,
                                    icon: Icons.copy_rounded,
                                    expand: true,
                                    onPressed: _copyFeedback,
                                  ),
                                ],
                              ),
                        ),
                        const SizedBox(height: AppTextStyles.spacingS),
                        _tile(
                          title: '关于 LOME',
                          trailing: _appVersion,
                          onTap:
                              () => _openSheet(
                                title: '关于 LOME',
                                children: [
                                  _sheetSection('LOME'),
                                  _sheetNote(
                                    '面向重要人际关系的双人情感深层交互与关系成长平台。'
                                    '记录、陪伴、沟通，留给真正在意的人。',
                                  ),
                                  _sheetDivider(),
                                  _sheetInfo('版本', _appVersion),
                                  _sheetInfo(
                                    '客户端',
                                    'Flutter 3 · Android / iOS / Web',
                                  ),
                                  _sheetInfo('服务端', '腾讯云开发 CloudBase'),
                                  _sheetInfo('团队', 'LOME 协作小队'),
                                  _sheetInfo('学校', '河南师范大学 软件学院'),
                                ],
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTextStyles.spacingL),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _notifySummary {
    const keys = [_kNotifyMessage, _kNotifyLetter, _kNotifyImportantDay];
    final on = keys.where((k) => _flags[k] ?? false).length;
    return on == 0 ? '全部关闭' : '$on/3 开启';
  }

  String get _aiSummary {
    final on =
        (_flags[_kAiRelationInsight] ?? false) ||
        (_flags[_kAiRewrite] ?? false);
    return on ? '已授权' : '未授权';
  }

  // ===== 弹层内的局部组件 =====
  Widget _sheetSection(String text) => Padding(
    padding: const EdgeInsets.only(top: AppTextStyles.spacingS),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(text, style: AppTextStyles.cardTitle),
    ),
  );

  Widget _sheetNote(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppTextStyles.spacingS),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(text, style: AppTextStyles.body),
    ),
  );

  Widget _sheetBullet(String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppTextStyles.spacingS),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 6, right: AppTextStyles.spacingS),
          child: _Dot(),
        ),
        Expanded(child: Text(text, style: AppTextStyles.body)),
      ],
    ),
  );

  Widget _sheetInfo(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: AppTextStyles.spacingS),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 76, child: Text(label, style: AppTextStyles.body)),
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
          ),
        ),
      ],
    ),
  );

  Widget _sheetDivider() => const Padding(
    padding: EdgeInsets.symmetric(vertical: AppTextStyles.spacingS),
    child: Divider(height: 1, thickness: 1, color: AppColors.border),
  );
}

/// 一个开关行：只用 AppButton 的两态（primary / ghost）表达，不新造控件。
class _PrefToggle extends StatelessWidget {
  const _PrefToggle({
    required this.label,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTextStyles.spacingS),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.cardTitle),
                const SizedBox(height: 2),
                Text(description, style: AppTextStyles.caption),
              ],
            ),
          ),
          const SizedBox(width: AppTextStyles.spacingM),
          AnimatedSwitcher(
            duration: AppMotion.base,
            child: AppButton(
              key: ValueKey<bool>(value),
              label: value ? '已开启' : '已关闭',
              variant:
                  value ? AppButtonVariant.primary : AppButtonVariant.ghost,
              size: AppButtonSize.small,
              onPressed: () => onChanged(!value),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: const BoxDecoration(
        color: AppColors.secondary,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// 统一底部弹层外壳：95% 白底 + 顶部圆角 + 唯一关闭按钮。
class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: const BoxDecoration(
          color: AppColors.surfaceSheet,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [BoxShadow(color: AppColors.shadow, blurRadius: 16)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppTextStyles.spacingM),
            Container(
              width: 40,
              height: 4,
              decoration: const BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.all(Radius.circular(2)),
              ),
            ),
            const SizedBox(height: AppTextStyles.spacingM),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTextStyles.spacingM,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title, style: AppTextStyles.dialogTitle),
                  ),
                  AppButton(
                    label: '关闭',
                    variant: AppButtonVariant.ghost,
                    size: AppButtonSize.small,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTextStyles.spacingS),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppTextStyles.spacingM,
                  0,
                  AppTextStyles.spacingM,
                  AppTextStyles.spacingL,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:uuid/uuid.dart';

/// M4.4 接入前的调试会话。只保留当前登录期间的内存数据，不读信件正文。
class LetterConversation {
  LetterConversation._(this._owner, this._partner, this._session);
  final String _owner, _partner;
  final Object _session;
  // 模拟 §3.5.19 的已就绪来信，首轮发送后改为从历史继续。
  final _messages = <String, (String, String)>{};
  bool get readyToChat => _messages.isEmpty;
  static final _archive = <(String, String, String), LetterConversation>{};
  static String? _login;
  static Object _sessionKey = Object();

  static Future<LetterConversation?> open(
    String relationship,
    String letterId,
  ) async {
    final auth = AuthService();
    final token = auth.token;
    final user = await auth.getCurrentUser();
    if (token != _login) {
      _archive.clear();
      _login = token;
      _sessionKey = Object();
    }
    if (token == null ||
        token.isEmpty ||
        auth.token != token ||
        user == null ||
        !user.isBound ||
        user.userId.isEmpty ||
        user.partnerId == null ||
        user.partnerId!.isEmpty ||
        relationship.isEmpty ||
        letterId.isEmpty) {
      return null;
    }
    return _archive.putIfAbsent((
      user.userId,
      relationship,
      letterId,
    ), () => LetterConversation._(user.userId, user.partnerId!, _sessionKey));
  }

  Future<bool> isCurrent() async {
    final auth = AuthService();
    final user = await auth.getCurrentUser();
    return _session == _sessionKey &&
        auth.token == _login &&
        user?.userId == _owner &&
        user?.partnerId == _partner &&
        user?.isBound == true;
  }

  Future<List<(String, String)>?> history() async {
    if (!await isCurrent()) return null;
    return List.unmodifiable(_messages.values);
  }

  Future<List<(String, String)>?> send(
    String text, {
    required String clientRequestId,
  }) async {
    if (!await isCurrent()) return null;
    const replies = [
      '读到哪一句时，你有了这样的感受？',
      '如果把刚才的感受写进回信，你想从哪里说起？',
      '还有什么想留在这里，慢慢想一想？',
    ];
    if (text.trim().isEmpty || clientRequestId.isEmpty) {
      throw const FormatException('深聊消息无效');
    }
    final existing = _messages[clientRequestId];
    if (existing != null && existing.$1 != text) {
      throw StateError('同一请求不能更改内容');
    }
    _messages.putIfAbsent(
      clientRequestId,
      () => (text, replies[_messages.length % replies.length]),
    );
    return List.unmodifiable(_messages.values);
  }
}

class LetterChatInvite extends StatefulWidget {
  const LetterChatInvite({
    super.key,
    required this.thread,
    required this.letterNo,
  });
  final LetterConversation thread;
  final String letterNo;
  static const prompt = '汤圆轻轻地读完了这封信，要聊聊吗';
  @override
  State<LetterChatInvite> createState() => _LetterChatInviteState();
}

class _LetterChatInviteState extends State<LetterChatInvite> {
  bool _opening = false;
  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    final thread = widget.thread;
    try {
      final history = await thread.history();
      if (!mounted || thread != widget.thread || history == null) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder:
              (_) => _LetterChatPage(
                thread: thread,
                initial: history,
                letterNo: widget.letterNo,
              ),
        ),
      );
      if (mounted && thread == widget.thread) setState(() {});
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Material(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _open,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.thread.readyToChat
                            ? LetterChatInvite.prompt
                            : '继续和汤圆聊这封信',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '仅自己可见 · 本地模拟',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.secondary),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _LetterChatPage extends StatefulWidget {
  const _LetterChatPage({
    required this.thread,
    required this.initial,
    required this.letterNo,
  });
  final LetterConversation thread;
  final String letterNo;
  final List<(String, String)> initial;
  @override
  State<_LetterChatPage> createState() => _LetterChatPageState();
}

class _LetterChatPageState extends State<_LetterChatPage>
    with WidgetsBindingObserver {
  final _text = TextEditingController();
  String? _requestId;
  late List<(String, String)> _rows = widget.initial;
  bool _busy = false, _hidden = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _text.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() => _hidden = true);
    if (state == AppLifecycleState.resumed) _resume();
  }

  Future<void> _resume() async {
    final valid = await widget.thread.isCurrent();
    if (!mounted) return;
    if (!valid) {
      Navigator.pop(context);
      return;
    }
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      setState(() => _hidden = false);
    }
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final next = await widget.thread.send(
        text,
        clientRequestId: _requestId ??= const Uuid().v4(),
      );
      if (!mounted) return;
      if (next == null) {
        Navigator.pop(context);
        return;
      }
      _requestId = null;
      _text.clear();
      _rows = next;
    } catch (_) {
      if (mounted) AppToast.error(context, '未确认发送，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _bubble(String text, {bool mine = false}) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * .78,
      ),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: mine ? AppColors.babyBlue : AppColors.surfaceGlass,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        text,
        style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      title: Text(
        '和汤圆聊聊 · ${widget.letterNo}',
        style: AppTextStyles.title,
        overflow: TextOverflow.ellipsis,
      ),
    ),
    body:
        _hidden
            ? const SizedBox.shrink()
            : SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      '仅自己可见 · 本地模拟，退出登录或重启后清空',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: _rows.length + 1,
                      itemBuilder: (_, index) {
                        if (index == _rows.length) {
                          return _bubble(LetterChatInvite.prompt);
                        }
                        final row = _rows[_rows.length - 1 - index];
                        return Column(
                          children: [
                            _bubble(row.$1, mine: true),
                            _bubble(row.$2),
                          ],
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _text,
                            onChanged: (_) => _requestId = null,
                            enabled: !_busy,
                            minLines: 1,
                            maxLines: 4,
                            style: AppTextStyles.body,
                            decoration: const InputDecoration(
                              hintText: '说说读完的感受…',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        AppButton(
                          label: '发送',
                          size: AppButtonSize.small,
                          loading: _busy,
                          onPressed: _send,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
  );
}

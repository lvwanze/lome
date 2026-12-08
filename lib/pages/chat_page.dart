import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/services/chat_service.dart';
import 'package:lome/styles/app_colors.dart';

/// 简单文本聊天页：复用夏季壁纸背景 + 白色半透明卡片风格（与慢信/留言板一致）
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const Color _paper = Color(0xFFFFFDF6);
  static const Color _softText = Color(0xFF776B65);
  static const Color _hintText = Color(0xFFBCB0AA);

  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocus = FocusNode();

  final List<ChatMessage> _messages = []; // 倒序存储（index 0 = 最新）
  ChatService? _chatService; // 由当前用户身份构造
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int? _nextCursor;
  bool _sending = false;
  bool _notBound = false;
  bool _polling = false;
  String _partnerName = 'Ta';

  /// 新消息轮询间隔（拉取式聊天，无法服务端推送）
  static const Duration _pollInterval = Duration(seconds: 5);
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _initIdentity();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _pollNewMessages());
  }

  // ============ 数据加载 ============
  Future<void> _initIdentity() async {
    try {
      final user = await AuthService().getUserInfo();
      if (!mounted) return;
      setState(() {
        _partnerName =
            (user.partnerNickname?.isNotEmpty ?? false)
                ? user.partnerNickname!
                : 'Ta';
      });
      if (user.userId.isEmpty ||
          user.partnerId == null ||
          user.partnerId!.isEmpty) {
        // 未绑定伴侣：聊天需要双方身份
        if (!mounted) return;
        setState(() {
          _notBound = true;
          _isLoading = false;
        });
        return;
      }
      _chatService = ChatService(
        userId: user.userId,
        partnerId: user.partnerId!,
      );
      await _loadMessages();
      if (!mounted) return;
      _startPolling();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showToast('身份加载失败，请重新进入', Colors.orange);
    }
  }

  Future<void> _loadMessages() async {
    final service = _chatService;
    if (service == null) return;
    try {
      final data = await service.fetchList(pageSize: 20);
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(data['list'] as List<ChatMessage>);
        _hasMore = data['hasMore'] as bool;
        _nextCursor = data['nextCursor'] as int?;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showToast('加载失败，请下拉重试', Colors.orange);
    }
  }

  /// 5 秒轮询：只做增量合并，不整表刷新（避免冲掉已翻出来的历史消息）
  Future<void> _pollNewMessages() async {
    final service = _chatService;
    if (service == null || _notBound || _polling || _isLoading) return;
    _polling = true;
    try {
      final data = await service.fetchList(pageSize: 20);
      if (!mounted) return;
      final latest = data['list'] as List<ChatMessage>;
      if (latest.isEmpty) return;

      // 1) 先同步已读状态（自己发的消息被对方读了 → 显示「已读」）
      final indexById = <String, int>{};
      for (var i = 0; i < _messages.length; i++) {
        indexById[_messages[i].id] = i;
      }
      var readChanged = false;
      for (final m in latest) {
        final idx = indexById[m.id];
        if (idx != null && _messages[idx].isRead != m.isRead) {
          _messages[idx] = m;
          readChanged = true;
        }
      }

      // 2) 再挑出本地没有的新消息，按时间倒序插到列表头部
      final newOnes =
          latest.where((m) => !indexById.containsKey(m.id)).toList();
      if (newOnes.isEmpty) {
        if (readChanged) setState(() {});
        return;
      }

      final wasAtBottom =
          !_scrollController.hasClients ||
          _scrollController.position.pixels < 40;
      setState(() {
        _messages.insertAll(0, newOnes);
      });
      if (wasAtBottom) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    } catch (_) {
      // 轮询失败静默处理，下一轮再试，不打扰用户
    } finally {
      _polling = false;
    }
  }

  // 滚到顶（reverse 列表的顶端）加载更早的消息
  void _onScroll() {
    if (!_hasMore || _isLoadingMore || _isLoading) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 80) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    final service = _chatService;
    if (service == null || _nextCursor == null) return;
    setState(() => _isLoadingMore = true);
    try {
      final data = await service.fetchList(pageSize: 20, cursor: _nextCursor);
      if (!mounted) return;
      setState(() {
        _messages.addAll(data['list'] as List<ChatMessage>);
        _hasMore = data['hasMore'] as bool;
        _nextCursor = data['nextCursor'] as int?;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  // ============ 发送 ============
  Future<void> _send() async {
    final service = _chatService;
    if (service == null) return;
    final text = _inputController.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    _inputController.clear();
    try {
      final msg = await service.send(text);
      if (!mounted) return;
      setState(() {
        _messages.insert(0, msg);
      });
    } catch (e) {
      _inputController.text = text; // 发送失败还原输入
      _showToast(
        e.toString().contains('Exception:') ? '发送失败，请重试' : '发送失败，请重试',
        Colors.orange,
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showToast(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ============ 时间分组标签 ============
  String _timeLabel(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final now = DateTime.now();
    final sameDay =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    String two(int n) => n.toString().padLeft(2, '0');
    if (sameDay) return '${two(dt.hour)}:${two(dt.minute)}';
    return '${dt.month}月${dt.day}日 ${two(dt.hour)}:${two(dt.minute)}';
  }

  // 是否需要在某条消息上方显示时间标签（与上一条间隔超过 10 分钟）
  bool _showTimeDivider(int index) {
    if (index == _messages.length - 1) return true;
    final diff = _messages[index].createTime - _messages[index + 1].createTime;
    return diff > 10 * 60 * 1000;
  }

  // ============ UI ============
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE8EBD8),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/summer_wallpaper_mobile.JPG',
            fit: BoxFit.cover,
          ),
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                Expanded(
                  child:
                      _isLoading
                          ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          )
                          : _notBound
                          ? _buildNotBoundView()
                          : _messages.isEmpty
                          ? _buildEmptyView()
                          : _buildMessageList(),
                ),
                if (!_notBound) _buildInputBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.pop(context);
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back_ios_new,
                size: 20,
                color: _softText,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _partnerName,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: _softText,
                  ),
                ),
                Text(
                  '聊天',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 56,
            color: Colors.white.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 12),
          Text(
            '还没有消息，说句话吧',
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotBoundView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.link_off,
            size: 56,
            color: Colors.white.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 12),
          Text(
            '还没有绑定伴侣\n绑定后就可以开始聊天啦',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              height: 1.6,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageList() {
    return ListView.builder(
      controller: _scrollController,
      reverse: true, // 最新消息在底部
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _messages.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= _messages.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            ),
          );
        }
        final msg = _messages[index];
        return Column(
          children: [
            if (_showTimeDivider(index))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _timeLabel(msg.createTime),
                    style: const TextStyle(fontSize: 12, color: _hintText),
                  ),
                ),
              ),
            _buildBubble(msg),
          ],
        );
      },
    );
  }

  Widget _buildBubble(ChatMessage msg) {
    final isMine = msg.isMine;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment:
            isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (isMine) ...[
            Text(
              msg.isRead ? '已读' : '',
              style: const TextStyle(fontSize: 11, color: _hintText),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72,
              ),
              decoration: BoxDecoration(
                color: isMine ? AppColors.primarySoft : _paper,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMine ? 18 : 4),
                  bottomRight: Radius.circular(isMine ? 4 : 18),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                msg.content,
                style: const TextStyle(
                  fontSize: 16,
                  color: _softText,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _inputController,
              focusNode: _inputFocus,
              maxLines: null,
              maxLength: 500,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              style: const TextStyle(fontSize: 16, color: _softText),
              decoration: const InputDecoration(
                hintText: '说点什么...',
                hintStyle: TextStyle(fontSize: 15, color: _hintText),
                border: InputBorder.none,
                counterText: '',
                contentPadding: EdgeInsets.symmetric(horizontal: 12),
                filled: false,
              ),
            ),
          ),
          GestureDetector(
            onTap: _send,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child:
                  _sending
                      ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                      : const Icon(Icons.send, size: 20, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

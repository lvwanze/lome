import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lome/models/message_model.dart';
import 'package:lome/pages/message_detail_page.dart';
import 'package:lome/pages/message_editor_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/services/message_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/home_scene_background.dart';

class MessageBoardPage extends StatefulWidget {
  const MessageBoardPage({super.key});

  @override
  State<MessageBoardPage> createState() => _MessageBoardPageState();
}

class _MessageBoardPageState extends State<MessageBoardPage>
    with WidgetsBindingObserver {
  final List<Message> _messages = [];
  final Map<String, int?> _updateTimes = {};
  late final Future<OpenedMessageHistory> _loadOpenHistory;
  OpenedMessageHistory? _openHistory;
  bool _isLoading = false;
  bool _hasMore = true;
  int? _nextCursor;
  int _requestId = 0;
  String? _error;
  String _currentTab = 'mine';
  String _partnerName = 'Ta';
  bool _showWeeklySummary = false;
  bool _openingPage = false;
  Timer? _refreshTimer;
  bool _refreshingMessages = false;

  bool get _isMine => _currentTab == 'mine';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _refreshVisibleMessages(),
    );
    _loadOpenHistory = OpenedMessageHistory.load();
    _loadPartnerName();
    _loadMessages();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshVisibleMessages();
  }

  Future<void> _refreshVisibleMessages() async {
    final state = WidgetsBinding.instance.lifecycleState;
    if (_isLoading ||
        _openingPage ||
        _refreshingMessages ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _refreshingMessages = true;
    final requestId = _requestId;
    final tab = _currentTab;
    final loaded = {for (final message in _messages) message.id: message};
    final oldest = _messages.isEmpty ? null : _messages.last.createTime;
    final pageSize = _messages.length.clamp(20, 50);
    final updates = <String, (Message, int?)>{};
    try {
      final history = await _loadOpenHistory;
      int? cursor;
      bool hasMore;
      var reachedLoadedEnd = false;
      // 从最新一页查到已加载的末尾，同时合并新留言和已有卡片的状态。
      do {
        if (!mounted || requestId != _requestId || _openingPage) return;
        final response = await MessageService.getList(
          type: tab,
          pageSize: pageSize,
          cursor: cursor,
        );
        if (!mounted ||
            requestId != _requestId ||
            _openingPage ||
            ModalRoute.of(context)?.isCurrent != true ||
            response['code'] != 0) {
          return;
        }
        final data = response['data'];
        final nextCursor = data['nextCursor'] as int?;
        hasMore =
            data['hasMore'] == true &&
            nextCursor != null &&
            (cursor == null || nextCursor < cursor);
        cursor = nextCursor;

        for (final row in (data['list'] as List).cast<Map<String, dynamic>>()) {
          final updated = _messageFromListItem(row);
          if (oldest != null && updated.createTime <= oldest) {
            reachedLoadedEnd = true;
            if (updated.createTime < oldest) break;
          }
          final previous = loaded[updated.id];
          final previousVersion = _updateTimes[updated.id];
          final version =
              OpenedMessageHistory.updateTimeOf(row) ?? previousVersion;
          if (previous == null ||
              updated.isRead != previous.isRead ||
              updated.hasReply != previous.hasReply ||
              updated.replyContent != previous.replyContent ||
              updated.content != previous.content ||
              updated.emotionTag != previous.emotionTag ||
              version != previousVersion) {
            updates[updated.id] = (updated, version);
          }
        }
      } while (oldest != null && hasMore && !reachedLoadedEnd);

      if (updates.isEmpty && (loaded.isNotEmpty || _error == null)) return;
      setState(() {
        if (loaded.isEmpty) {
          _openHistory = history;
          _nextCursor = cursor;
          _hasMore = hasMore;
          _error = null;
        }
        for (var i = 0; i < _messages.length; i++) {
          final previous = _messages[i];
          final entry = updates.remove(previous.id);
          if (entry != null && identical(previous, loaded[previous.id])) {
            final (message, version) = entry;
            _messages[i] = message;
            _updateTimes[message.id] = version;
          }
        }
        if (updates.isNotEmpty) {
          for (final (message, version) in updates.values) {
            _messages.add(message);
            _updateTimes[message.id] = version;
          }
          _messages.sort((a, b) => b.createTime.compareTo(a.createTime));
        }
      });
    } catch (_) {
      // 网络恢复后，下一次检查继续。
    } finally {
      _refreshingMessages = false;
    }
  }

  Message _messageFromListItem(Map<String, dynamic> item) => Message.fromJson({
    ...item,
    'isRead': MessageService.hasReadReceipt(item),
  });

  Future<void> _loadPartnerName() async {
    try {
      final user = await AuthService().getUserInfo();
      final name = user.partnerNickname;
      if (mounted && name != null && name.isNotEmpty) {
        setState(() => _partnerName = name);
      }
    } catch (_) {
      // 昵称不可用时，标签继续使用默认称呼。
    }
  }

  Future<void> _loadMessages({bool refresh = false}) async {
    if (!refresh && (_isLoading || !_hasMore)) return;
    final requestId = ++_requestId;
    setState(() {
      if (refresh) {
        _messages.clear();
        _updateTimes.clear();
        _nextCursor = null;
        _hasMore = true;
      }
      _error = null;
      _isLoading = true;
    });
    try {
      final response = await MessageService.getList(
        type: _currentTab,
        cursor: _nextCursor,
      );
      final history = await _loadOpenHistory;
      // 切换标签或刷新以后，旧请求即使后到，也不能写进当前列表。
      if (!mounted || requestId != _requestId) return;
      if (response['code'] != 0) {
        setState(() => _error = response['message'] ?? '留言加载失败，请重试');
        return;
      }
      final data = response['data'];
      final entries =
          (data['list'] as List)
              .cast<Map<String, dynamic>>()
              .map(
                (item) => (
                  _messageFromListItem(item),
                  OpenedMessageHistory.updateTimeOf(item),
                ),
              )
              .toList();
      setState(() {
        _openHistory = history;
        for (final (message, updateTime) in entries) {
          _messages.add(message);
          _updateTimes[message.id] = updateTime;
        }
        _hasMore =
            data['hasMore'] == true &&
            data['nextCursor'] != null &&
            data['nextCursor'] != _nextCursor;
        _nextCursor = data['nextCursor'];
      });
    } catch (_) {
      if (mounted && requestId == _requestId) {
        setState(() => _error = '留言加载失败，请检查网络');
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _switchTab(String tab) {
    if (_currentTab == tab) return;
    _currentTab = tab;
    _loadMessages(refresh: true);
  }

  Future<void> _navigateToEditor() async {
    if (_openingPage) return;
    _openingPage = true;
    final bool? saved;
    try {
      saved = await Navigator.of(
        context,
      ).push<bool>(MaterialPageRoute(builder: (_) => const NewMessagePage()));
    } finally {
      _openingPage = false;
    }
    if (mounted && saved == true) {
      _currentTab = 'mine';
      await _loadMessages(refresh: true);
    }
  }

  void _updateMessage(Message message) {
    if (!mounted) return;
    final index = _messages.indexWhere((item) => item.id == message.id);
    if (index != -1) setState(() => _messages[index] = message);
  }

  Future<void> _navigateToDetail(Message message) async {
    if (_openingPage) return;
    _openingPage = true;
    final isMine = _isMine;
    final listedUpdateTime = _updateTimes[message.id];
    final history = _openHistory;
    final bool? changed;
    try {
      changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder:
              (_) => MessageDetailPage(
                message: message,
                isMine: isMine,
                onMessageChanged: _updateMessage,
                onOpened: (opened, updateTime) {
                  final version = updateTime ?? listedUpdateTime;
                  if (mounted) _updateTimes[opened.id] = version;
                  if (history != null) {
                    unawaited(history.remember(opened, version));
                  }
                },
              ),
        ),
      );
    } finally {
      _openingPage = false;
    }
    if (mounted && isMine && changed == true) {
      await _loadMessages(refresh: true);
    }
  }

  Widget _buildWeeklySummary() {
    final today = DateTime.now();
    final cutoff =
        DateTime(today.year, today.month, today.day - 6).millisecondsSinceEpoch;
    final recent = _messages.where((message) => message.createTime >= cutoff);
    final counts = <String, int>{};
    for (final message in recent) {
      final tag = message.emotionTag;
      if (tag != null && tag.isNotEmpty) counts[tag] = (counts[tag] ?? 0) + 1;
    }
    final author = _isMine ? '你' : _partnerName;
    final count = recent.length;
    var summary =
        count == 0 ? '近 7 天，$author还没有写留言。' : '近 7 天，$author写了 $count 条留言。';
    if (counts.isNotEmpty) {
      final top = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
      summary += '「${top.key}」出现了 ${top.value} 次。';
    }
    if (_hasMore &&
        _messages.isNotEmpty &&
        _messages.last.createTime >= cutoff) {
      summary += '仅统计已加载的留言。';
    }
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.auto_graph, color: AppColors.secondary),
          const SizedBox(width: AppTextStyles.spacingS),
          Expanded(child: Text(summary, style: AppTextStyles.body)),
        ],
      ),
    );
  }

  Widget _tabButton(String label, String tab) {
    final selected = _currentTab == tab;
    return Expanded(
      child: Semantics(
        selected: selected,
        child: AppButton(
          label: label,
          size: AppButtonSize.medium,
          expand: true,
          variant: selected ? AppButtonVariant.primary : AppButtonVariant.ghost,
          foregroundColor: Colors.white,
          onPressed: () => _switchTab(tab),
        ),
      ),
    );
  }

  Widget _buildMessageCard(Message message) {
    final sealed =
        !_isMine &&
        !message.isRead &&
        _openHistory?.contains(message, _updateTimes[message.id]) != true;
    final author =
        message.authorName.isNotEmpty
            ? message.authorName
            : (_isMine ? '我' : _partnerName);
    final emotion = message.emotionTag;
    final reply = message.replyContent;
    return AppCard(
      onTap: () => _navigateToDetail(message),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.sand,
                child: Text(
                  author.characters.first,
                  style: AppTextStyles.cardTitle,
                ),
              ),
              const SizedBox(width: AppTextStyles.spacingS),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.cardTitle,
                    ),
                    Text(
                      formatMessageTime(message.createTime),
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isMine)
                Text(
                  message.isRead ? '已读' : '未读',
                  style: AppTextStyles.navLabel.copyWith(
                    color:
                        message.isRead
                            ? AppColors.success
                            : AppColors.textSecondary,
                  ),
                )
              else
                Icon(
                  sealed ? Icons.mail : Icons.drafts,
                  semanticLabel: sealed ? '未读' : '已拆封',
                  color: sealed ? AppColors.warning : AppColors.secondary,
                ),
            ],
          ),
          const SizedBox(height: AppTextStyles.spacingS),
          if (sealed)
            Row(
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: AppColors.secondary,
                ),
                const SizedBox(width: AppTextStyles.spacingS),
                Expanded(child: Text('点击拆开留言', style: AppTextStyles.body)),
                if (message.images.isNotEmpty)
                  const Icon(
                    Icons.photo_library_outlined,
                    size: 18,
                    color: AppColors.secondary,
                  ),
              ],
            )
          else ...[
            if (message.content.isNotEmpty)
              Text(
                message.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            if (message.images.isNotEmpty) ...[
              const SizedBox(height: AppTextStyles.spacingS),
              Wrap(
                spacing: AppTextStyles.spacingS,
                runSpacing: AppTextStyles.spacingS,
                children: [
                  for (final url in message.images)
                    MessageImageThumbnail.network(url, size: 60),
                ],
              ),
            ],
            if (emotion != null && emotion.isNotEmpty) ...[
              const SizedBox(height: AppTextStyles.spacingXS),
              Text(emotion, style: AppTextStyles.navLabel),
            ],
            if (message.hasReply && reply != null) ...[
              const SizedBox(height: AppTextStyles.spacingS),
              Row(
                children: [
                  const Icon(Icons.reply, size: 16, color: AppColors.secondary),
                  const SizedBox(width: AppTextStyles.spacingXS),
                  Expanded(
                    child: Text(
                      reply,
                      style: AppTextStyles.body,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildList() {
    return RefreshIndicator(
      onRefresh: () => _loadMessages(refresh: true),
      color: AppColors.secondary,
      backgroundColor: AppColors.surfaceSheet,
      child: CustomScrollView(
        key: ValueKey(_currentTab),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (_messages.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child:
                  _isLoading
                      ? const AppStateView.loading(message: '正在加载留言…')
                      : _error != null
                      ? AppStateView.error(
                        message: _error,
                        onRetry: _loadMessages,
                      )
                      : AppStateView.empty(
                        icon: Icons.chat_bubble_outline,
                        message:
                            _isMine ? '你还没有留言，写下第一句话吧' : '$_partnerName 还没有留言',
                      ),
            )
          else ...[
            SliverList.separated(
              itemCount: _messages.length,
              itemBuilder: (_, index) => _buildMessageCard(_messages[index]),
              separatorBuilder:
                  (_, _) => const SizedBox(height: AppTextStyles.spacingS),
            ),
            if (_hasMore)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppTextStyles.spacingM,
                  ),
                  child:
                      _error != null
                          ? AppStateView.error(
                            message: _error,
                            onRetry: _loadMessages,
                          )
                          : AppButton(
                            label: '加载更多',
                            loading: _isLoading,
                            size: AppButtonSize.medium,
                            variant: AppButtonVariant.secondary,
                            onPressed: _loadMessages,
                          ),
                ),
              ),
            const SliverToBoxAdapter(
              child: SizedBox(height: AppTextStyles.spacingM),
            ),
          ],
        ],
      ),
    );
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
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTextStyles.spacingM,
            ),
            child: Column(
              children: [
                const AppPageHeader(
                  title: '留言板',
                  bottomGap: AppTextStyles.spacingM,
                ),
                Row(
                  children: [
                    _tabButton('我的留言', 'mine'),
                    const SizedBox(width: AppTextStyles.spacingS),
                    _tabButton('$_partnerName的留言', 'partner'),
                  ],
                ),
                const SizedBox(height: AppTextStyles.spacingS),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: AppButton(
                        label: _showWeeklySummary ? '收起状态' : '本周状态',
                        icon: Icons.auto_graph,
                        size: AppButtonSize.small,
                        variant: AppButtonVariant.secondary,
                        foregroundColor: Colors.white,
                        onPressed:
                            () => setState(
                              () => _showWeeklySummary = !_showWeeklySummary,
                            ),
                      ),
                    ),
                    const SizedBox(width: AppTextStyles.spacingS),
                    Flexible(
                      child: AppButton(
                        label: '写留言',
                        icon: Icons.add,
                        size: AppButtonSize.small,
                        foregroundColor: Colors.white,
                        onPressed: _navigateToEditor,
                      ),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: AppMotion.base,
                  curve: AppMotion.standard,
                  child:
                      _showWeeklySummary &&
                              (_messages.isNotEmpty ||
                                  (!_isLoading && _error == null))
                          ? Padding(
                            padding: const EdgeInsets.only(
                              top: AppTextStyles.spacingS,
                            ),
                            child: _buildWeeklySummary(),
                          )
                          : const SizedBox.shrink(),
                ),
                const SizedBox(height: AppTextStyles.spacingS),
                Expanded(child: _buildList()),
              ],
            ),
          ),
          ),
        ],
      ),
    );
  }
}

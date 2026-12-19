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
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/home_scene_background.dart';
import 'package:lome/widgets/pressable_scale.dart';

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
  ({String id, double height})? _liftedCard;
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

  Future<void> _navigateToDetail(
    Message message, {
    required bool sealed,
    required MessagePaper paper,
    required double cardHeight,
  }) async {
    if (_openingPage) return;
    _openingPage = true;
    final isMine = _isMine;
    final listedUpdateTime = _updateTimes[message.id];
    final history = _openHistory;
    final bool? changed;
    // 纸条移到弹窗时留下等高空位，避免列表跟着拆封动作滚动或露出两份正文。
    setState(() => _liftedCard = (id: message.id, height: cardHeight));
    try {
      changed = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        barrierColor: AppColors.homeBackdrop.withValues(alpha: .7),
        builder:
            (_) => MessageDetailPage(
              message: message,
              isMine: isMine,
              paper: paper,
              unfoldOnOpen: sealed,
              onMessageChanged: _updateMessage,
              onOpened: (opened, updateTime) {
                final version = updateTime ?? listedUpdateTime;
                if (mounted) _updateTimes[opened.id] = version;
                if (history != null) {
                  unawaited(history.remember(opened, version));
                }
              },
            ),
      );
    } finally {
      _openingPage = false;
      if (mounted) setState(() => _liftedCard = null);
    }
    if (mounted && isMine && changed == true) {
      await _loadMessages(refresh: true);
    }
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
          foregroundColor:
              selected ? AppColors.homeNight : AppColors.textPrimary,
          onPressed: () => _switchTab(tab),
        ),
      ),
    );
  }

  Widget _buildMessageCard(Message message) {
    final lifted = _liftedCard;
    final sealed =
        !_isMine &&
        !message.isRead &&
        _openHistory?.contains(message, _updateTimes[message.id]) != true;
    final author =
        message.authorName.isNotEmpty
            ? message.authorName
            : (_isMine ? '我' : _partnerName);
    return FutureBuilder(
      key: ValueKey(message.id),
      future: MessagePaper.preferences,
      builder: (cardContext, snapshot) {
        final paper = MessagePaper.lookup(snapshot.data, message.id);
        return AnimatedSwitcher(
          duration:
              MediaQuery.disableAnimationsOf(cardContext)
                  ? Duration.zero
                  : AppMotion.base,
          switchInCurve: AppMotion.standard,
          switchOutCurve: AppMotion.standard,
          child:
              lifted != null && lifted.id == message.id
                  ? SizedBox(height: lifted.height)
                  : PressableScale(
                    key: ValueKey(message.id),
                    pressedScale: .98,
                    onTap:
                        () => _navigateToDetail(
                          message,
                          sealed: sealed,
                          paper: paper,
                          cardHeight: cardContext.size!.height,
                        ),
                    child: MessagePaperNote(
                      message: message,
                      author: author,
                      isMine: _isMine,
                      paper: paper,
                      sealed: sealed,
                    ),
                  ),
        );
      },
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
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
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
                      Align(
                        alignment: Alignment.centerRight,
                        child: AppButton(
                          label: '写留言',
                          icon: Icons.add,
                          size: AppButtonSize.small,
                          foregroundColor: AppColors.homeNight,
                          onPressed: _navigateToEditor,
                        ),
                      ),
                      const SizedBox(height: AppTextStyles.spacingS),
                      Expanded(child: _buildList()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

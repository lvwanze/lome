import 'package:flutter/material.dart';
import 'package:lome/services/message_service.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/models/message_model.dart';
import 'package:lome/pages/message_detail_page.dart';
import 'package:lome/pages/message_editor_page.dart';
import 'package:lome/widgets/app_network_image.dart';

class MessageBoardPage extends StatefulWidget {
  const MessageBoardPage({super.key});

  @override
  State<MessageBoardPage> createState() => _MessageBoardPageState();
}

class _MessageBoardPageState extends State<MessageBoardPage> {
  final List<Message> _messages = [];
  bool _isLoading = true;
  bool _hasMore = true;
  int? _nextCursor;
  String _currentTab = 'mine';
  String _partnerName = 'Ta';

  @override
  void initState() {
    super.initState();
    _loadPartnerName();
    _loadMessages();
    // 不在进入列表页时批量已读：已读只能由「打开某一条详情」触发
    // （后端 messageDetail 的单条兜底已覆盖这一行为，这里不再调用 markAllRead）
  }

  // ============ 获取伴侣昵称 ============
  Future<void> _loadPartnerName() async {
    try {
      final user = await AuthService().getUserInfo();
      if (mounted) {
        setState(() {
          _partnerName = user.partnerNickname ?? 'Ta';
        });
      }
      print('【留言板】伴侣昵称: $_partnerName');
    } catch (e) {
      print('【留言板】获取伴侣昵称失败: $e');
    }
  }

  // ============ 数据加载 ============
  Future<void> _loadMessages({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        _messages.clear();
        _nextCursor = null;
        _hasMore = true;
      });
    }
    if (!_hasMore) return;
    setState(() => _isLoading = true);

    try {
      final response = await MessageService.getList(
        type: _currentTab,
        pageSize: 20,
        cursor: _nextCursor,
      );

      if (response['code'] == 0) {
        final data = response['data'];
        final list =
            (data['list'] as List?)?.map((e) => Message.fromJson(e)).toList() ??
            [];
        setState(() {
          _messages.addAll(list);
          _hasMore = data['hasMore'] ?? false;
          _nextCursor = data['nextCursor'];
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // ============ 本周留言状态（纯本地统计，不调用新接口） ============
  bool _showWeeklySummary = false;

  /// 统计当前 tab 最近 7 天（含今天）的留言条数与各情绪标签出现次数。
  /// 只统计已加载到本地的留言（首页 20 条），一周内超过 20 条时数字会偏少。
  Map<String, dynamic> _buildWeeklySummary() {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));
    final cutoff = DateTime(weekAgo.year, weekAgo.month, weekAgo.day);

    // _messages 已经是当前 tab（我的/Ta的）按 authorId 过滤后的结果，这里只再按时间过滤
    final weekMessages =
        _messages.where((m) {
          final t = DateTime.fromMillisecondsSinceEpoch(m.createTime);
          return !t.isBefore(cutoff);
        }).toList();

    final tagCounts = <String, int>{};
    for (final m in weekMessages) {
      final tag = m.emotionTag;
      if (tag != null && tag.isNotEmpty) {
        tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
      }
    }
    final topTag =
        tagCounts.entries.isEmpty
            ? null
            : (tagCounts.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value)))
                .first;

    return {
      'count': weekMessages.length,
      'topTag': topTag?.key,
      'topTagCount': topTag?.value ?? 0,
      'tagCounts': tagCounts,
    };
  }

  void _toggleWeeklySummary() {
    setState(() => _showWeeklySummary = !_showWeeklySummary);
  }

  Widget _buildWeeklySummaryCard() {
    final summary = _buildWeeklySummary();
    final count = summary['count'] as int;
    final topTag = summary['topTag'] as String?;
    final topTagCount = summary['topTagCount'] as int;

    String text;
    if (count == 0) {
      text =
          _currentTab == 'mine'
              ? '这周你还没有写留言，想说点什么吗？'
              : '这周 $_partnerName 还没有写留言';
    } else if (topTag != null) {
      text =
          _currentTab == 'mine'
              ? '这周你写了 $count 条留言，其中「$topTag」出现了 $topTagCount 次'
              : '这周 $_partnerName 写了 $count 条留言，其中「$topTag」出现了 $topTagCount 次';
    } else {
      text =
          _currentTab == 'mine'
              ? '这周你写了 $count 条留言'
              : '这周 $_partnerName 写了 $count 条留言';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_graph, size: 20, color: Color(0xFF94847D)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, color: Color(0xFF776B65)),
            ),
          ),
          GestureDetector(
            onTap: _toggleWeeklySummary,
            child: const Icon(Icons.close, size: 18, color: Color(0xFFB8A8A2)),
          ),
        ],
      ),
    );
  }

  void _switchTab(String tab) {
    if (_currentTab == tab) return;
    setState(() {
      _currentTab = tab;
      _messages.clear();
      _nextCursor = null;
      _hasMore = true;
    });
    _loadMessages();
  }

  void _navigateToEditor() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NewMessagePage()),
    ).then((result) {
      if (result == true) {
        _loadMessages(refresh: true);
      }
    });
  }

  void _navigateToDetail(Message message) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MessageDetailPage(message: message)),
    );
    if (!mounted) return;

    // 详情页里有变化（已读 / 回应 / 编辑 / 删除）：整页刷新拿服务端最新状态
    if (result == true) {
      _loadMessages(refresh: true);
      return;
    }

    // 打开过对方的留言 = 这一条已读（只改这一条，其他留言状态不动）
    if (_currentTab == 'partner' && !message.isRead) {
      setState(() {
        final index = _messages.indexWhere((m) => m.id == message.id);
        if (index != -1) {
          _messages[index] = _messages[index].copyWith(isRead: true);
        }
      });
    }
  }

  // ============ 查看图片 ============
  void _showImagePreview(String imageUrl) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => Scaffold(
              backgroundColor: Colors.black,
              body: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Center(
                  child: InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 4.0,
                    child: AppNetworkImage(
                      imageUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (ctx, error, stack) {
                        return const Icon(
                          Icons.broken_image,
                          size: 80,
                          color: Colors.grey,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
      ),
    );
  }

  Widget _buildBackButton(VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        width: 48,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF6EFE4).withOpacity(0.16),
          border: Border.all(
            color: const Color(0xFFF6EFE4).withOpacity(0.28),
            width: 1,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 2,
              offset: Offset(0, 1),
              spreadRadius: 0,
            ),
          ],
        ),
        child: const Icon(
          Icons.arrow_back_ios_new,
          size: 18,
          color: Color(0xFF98B4BC),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: _buildBackButton(() => Navigator.pop(context)),
        ),
        const Text(
          "留言板",
          style: TextStyle(
            fontSize: 28,
            color: Color(0xFFBED5DB),
            letterSpacing: 2,
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: _navigateToEditor,
            child: Container(
              width: 48,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF6EFE4).withOpacity(0.16),
                border: Border.all(
                  color: const Color(0xFFF6EFE4).withOpacity(0.28),
                  width: 1,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0D000000),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: const Icon(Icons.add, size: 22, color: Color(0xFF98B4BC)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabBar() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.35),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTabItem("我的留言", "mine"),
            const SizedBox(width: 4),
            _buildTabItem("$_partnerName的留言", "partner"),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(String label, String tab) {
    final isSelected = _currentTab == tab;
    return GestureDetector(
      onTap: () => _switchTab(tab),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color:
              isSelected ? Colors.white.withOpacity(0.8) : Colors.transparent,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 16,
            color:
                isSelected ? const Color(0xFF776B65) : const Color(0xFFB8A8A2),
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    if (_isLoading && _messages.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFB8A8A2)),
      );
    }

    if (_messages.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      onRefresh: () => _loadMessages(refresh: true),
      color: const Color(0xFFB8A8A2),
      backgroundColor: Colors.white.withOpacity(0.9),
      child: ListView.separated(
        itemCount: _messages.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (ctx, index) {
          if (index == _messages.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFFB8A8A2),
                  ),
                ),
              ),
            );
          }
          return _buildMessageCard(_messages[index]);
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    final isMine = _currentTab == 'mine';
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 64,
            color: const Color(0xFFB8A8A2).withOpacity(0.5),
          ),
          const SizedBox(height: 16),
          Text(
            isMine ? "你还没有留言，写下第一句话吧" : "$_partnerName 还没有留言",
            style: const TextStyle(fontSize: 18, color: Color(0xFFB8A8A2)),
          ),
        ],
      ),
    );
  }

  // ============ 留言卡片 ============
  Widget _buildMessageCard(Message message) {
    final isPartnerTab = _currentTab == 'partner';
    final isSealed = isPartnerTab && !message.isRead;

    return GestureDetector(
      onTap: () => _navigateToDetail(message),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.75),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ===== 头部 =====
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8E2DD),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(
                    child: Text(
                      message.authorName.isNotEmpty
                          ? message.authorName[0]
                          : '?',
                      style: const TextStyle(
                        fontSize: 18,
                        color: Color(0xFFB8A8A2),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            // 作者名已经是「我」或伴侣昵称，不再额外叠加一个同义角标
                            message.authorName.isNotEmpty
                                ? message.authorName
                                : _partnerName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF776B65),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _formatTime(message.createTime),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB8A8A2),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isPartnerTab)
                  Icon(
                    isSealed ? Icons.mail : Icons.drafts,
                    size: 28,
                    color:
                        isSealed
                            ? const Color(0xFFE8A87C)
                            : const Color(0xFFD4C8C0),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // ===== 内容 =====
            if (isSealed) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE8E2DD), width: 1),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 18,
                      color: Color(0xFFB8A8A2),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      "点击拆开留言",
                      style: TextStyle(
                        fontSize: 15,
                        color: Color(0xFF94847D),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const Spacer(),
                    if (message.images.isNotEmpty)
                      const Icon(
                        Icons.photo_library_outlined,
                        size: 16,
                        color: Color(0xFFB8A8A2),
                      ),
                  ],
                ),
              ),
            ] else ...[
              // 显示内容摘要
              Text(
                message.content.length > 30
                    ? '${message.content.substring(0, 30)}...'
                    : message.content,
                style: const TextStyle(fontSize: 16, color: Color(0xFF776B65)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              // ===== 图片（真实图片 + 点击查看） =====
              if (message.images.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      message.images.map((img) {
                        return GestureDetector(
                          onTap: () => _showImagePreview(img),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: AppNetworkImage(
                              img,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              errorBuilder: (ctx, error, stack) {
                                return Container(
                                  width: 60,
                                  height: 60,
                                  color: const Color(0xFFE8E2DD),
                                  child: const Icon(
                                    Icons.broken_image,
                                    color: Color(0xFFB8A8A2),
                                  ),
                                );
                              },
                              loadingBuilder: (ctx, child, progress) {
                                if (progress == null) return child;
                                return Container(
                                  width: 60,
                                  height: 60,
                                  color: const Color(0xFFE8E2DD),
                                  child: const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFFB8A8A2),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      }).toList(),
                ),
              ],
              if (message.emotionTag != null &&
                  message.emotionTag!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    message.emotionTag!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF94847D),
                    ),
                  ),
                ),
              ],
              if (message.hasReply && message.replyContent != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.reply,
                        size: 14,
                        color: Color(0xFF94847D),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          message.replyContent!,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF94847D),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  String _formatTime(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return '今天 ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    return '${date.month}月${date.day}日 ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE8EBD8),
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage("assets/images/summer_wallpaper_mobile.JPG"),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 40),
                _buildTopBar(),
                const SizedBox(height: 16),
                Center(
                  child: Container(
                    width: 1600.0,
                    height: 10.0,
                    decoration: BoxDecoration(
                      color: const Color(0xFFAFC5AE).withOpacity(0.3),
                      borderRadius: BorderRadius.circular(100.0),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                _buildTabBar(),
                const SizedBox(height: 8),
                if (!_showWeeklySummary)
                  GestureDetector(
                    onTap: _toggleWeeklySummary,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_graph,
                            size: 16,
                            color: Color(0xFF94847D),
                          ),
                          SizedBox(width: 4),
                          Text(
                            "本周状态",
                            style: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF94847D),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                if (_showWeeklySummary && !_isLoading)
                  _buildWeeklySummaryCard(),
                Expanded(child: _buildMessageList()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

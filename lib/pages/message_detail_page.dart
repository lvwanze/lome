import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lome/models/message_model.dart';
import 'package:lome/pages/message_editor_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/services/message_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_dialog.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:lome/widgets/home_scene_background.dart';

class MessageDetailPage extends StatefulWidget {
  const MessageDetailPage({
    super.key,
    required this.message,
    this.isMine,
    this.onMessageChanged,
    this.onOpened,
  });

  final Message message;
  final bool? isMine;
  final ValueChanged<Message>? onMessageChanged;
  final void Function(Message, int? updateTime)? onOpened;

  @override
  State<MessageDetailPage> createState() => _MessageDetailPageState();
}

class _MessageDetailPageState extends State<MessageDetailPage> {
  late Message _message;
  final _replyController = TextEditingController();
  bool _isMine = false;
  bool _loading = false;
  bool _busy = false;
  bool _writingReply = false;
  bool _changed = false;
  String? _loadError;
  Timer? _receiptTimer;
  Future<void>? _checkingReceipt;
  bool _refreshingSentMessage = false;
  int? _openedVersion;

  @override
  void initState() {
    super.initState();
    _message = widget.message;
    _loadMessage();
  }

  @override
  void dispose() {
    _receiptTimer?.cancel();
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _loadMessage() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final onChanged = widget.onMessageChanged;
    try {
      final isMine = widget.isMine;
      if (isMine == null) {
        final auth = await AuthService.init();
        final user = await auth.getCurrentUser();
        if (!mounted) return;
        if (user == null || user.userId.isEmpty) {
          setState(() => _loadError = '无法确认当前账号，请重新登录');
          return;
        }
        _isMine = user.userId == _message.authorId;
      } else {
        _isMine = isMine;
      }
      final response = await MessageService.getDetail(_message.id);
      if (response['code'] != 0) {
        if (mounted) {
          setState(() => _loadError = response['message'] ?? '留言打开失败，请重试');
        }
        return;
      }
      final opened = _messageFromDetail(response['data']);
      if (opened == null) {
        if (mounted) setState(() => _loadError = '留言打开失败，请重试');
        return;
      }
      // 提前返回时，服务端回执仍可同步，本机只记录真正展示的正文。
      _openedVersion = OpenedMessageHistory.updateTimeOf(response['data']);
      if (!_isMine && mounted && ModalRoute.of(context)?.isCurrent == true) {
        widget.onOpened?.call(opened, _openedVersion);
      }
      _message = opened;
      onChanged?.call(opened);
      if (!opened.isRead && !_isMine) {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
          unawaited(_checkReceipt(onChanged));
        } else {
          // 先显示正文，给服务器片刻时间写入，再核对回执。
          _receiptTimer = Timer(
            const Duration(seconds: 1),
            () => _checkReceipt(onChanged),
          );
        }
      } else if (_isMine && mounted) {
        _receiptTimer = Timer.periodic(
          const Duration(seconds: 6),
          (_) => _refreshSentMessage(),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _loadError = '留言加载失败，请检查网络');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshSentMessage() async {
    final state = WidgetsBinding.instance.lifecycleState;
    if (_refreshingSentMessage ||
        _loading ||
        _busy ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    _refreshingSentMessage = true;
    final previous = _message;
    try {
      final response = await MessageService.getDetail(previous.id);
      if (!mounted || response['code'] != 0) return;
      var updated = _messageFromDetail(response['data']);
      if (updated == null) return;

      final version = OpenedMessageHistory.updateTimeOf(response['data']);
      if (!updated.isRead &&
          await MessageService.confirmRead(
            updated,
            isMine: true,
            version: version ?? _openedVersion,
            detailResponse: response,
          )) {
        updated = updated.copyWith(isRead: true);
      }
      if (!mounted ||
          _busy ||
          !identical(_message, previous) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      if (updated.isRead != previous.isRead ||
          updated.hasReply != previous.hasReply ||
          updated.replyContent != previous.replyContent ||
          updated.replyAuthorName != previous.replyAuthorName ||
          updated.content != previous.content ||
          version != _openedVersion) {
        setState(() {
          _message = updated!;
          _openedVersion = version;
        });
        widget.onMessageChanged?.call(_message);
      }
    } catch (_) {
      // 保留当前详情，等下一次刷新。
    } finally {
      _refreshingSentMessage = false;
    }
  }

  Future<void> _checkReceipt(ValueChanged<Message>? onChanged) {
    if (!_isMine) _receiptTimer?.cancel();
    return _checkingReceipt ??= _updateReceipt(onChanged).whenComplete(() {
      _checkingReceipt = null;
    });
  }

  Future<void> _updateReceipt(ValueChanged<Message>? onChanged) async {
    if (_message.isRead ||
        !await MessageService.confirmRead(
          _message,
          isMine: _isMine,
          version: _openedVersion,
        )) {
      return;
    }
    _receiptTimer?.cancel();
    _message = _message.copyWith(isRead: true);
    onChanged?.call(_message);
    if (mounted) setState(() {});
  }

  Message? _messageFromDetail(Object? data) {
    if (data is! Map<String, dynamic>) return null;
    final id = data['id'] ?? data['_id'];
    if (id == null) {
      // 兼容单条详情请求只返回已读回执的响应。
      return MessageService.hasReadReceipt(data)
          ? _message.copyWith(isRead: true)
          : null;
    }
    if (id != _message.id) return null;
    final reply = data['reply'] as Map<String, dynamic>?;
    return Message.fromJson({
      ..._message.toJson(),
      ...data,
      'isRead': MessageService.hasReadReceipt(data),
      if (data.containsKey('reply')) ...{
        'hasReply': reply != null,
        'replyContent': reply?['content'],
        'replyAuthorId': reply?['authorId'],
        'replyAuthorName': reply?['authorName'],
      },
    });
  }

  Future<void> _submitReply() async {
    if (_busy || !_writingReply) return;
    final content = _replyController.text.trim();
    if (content.isEmpty) {
      AppToast.warning(context, '请输入回应内容');
      return;
    }
    setState(() => _busy = true);
    final onChanged = widget.onMessageChanged;
    try {
      final response = await MessageService.reply(
        messageId: _message.id,
        content: content,
      );
      if (response['code'] != 0) {
        if (mounted) AppToast.error(context, response['message'] ?? '回应失败，请重试');
        return;
      }
      _message = _message.copyWith(
        hasReply: true,
        replyContent: content,
        replyAuthorName: '我',
      );
      onChanged?.call(_message);
      if (mounted) {
        FocusScope.of(context).unfocus();
        setState(() {
          _writingReply = false;
          _changed = true;
        });
        _replyController.clear();
        AppToast.success(context, '回应成功');
      }
      await _checkingReceipt;
      if (!_message.isRead) await _checkReceipt(onChanged);
    } catch (_) {
      if (mounted) AppToast.error(context, '回应失败，请检查网络后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteMessage() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final confirmed = await AppDialog.confirm(
        context,
        title: '删除留言',
        content: '确定要删除这条留言吗？删除后无法恢复。',
        confirmText: '确认删除',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
      final response = await MessageService.delete(_message.id);
      if (!mounted) return;
      if (response['code'] != 0) {
        AppToast.error(context, response['message'] ?? '删除失败，请重试');
        return;
      }
      AppToast.success(context, '留言已删除');
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) AppToast.error(context, '删除失败，请检查网络后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editMessage() async {
    if (_busy) return;
    setState(() => _busy = true);
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NewMessagePage(existingMessage: _message.toJson()),
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved == true) Navigator.of(context).pop(true);
  }

  Widget _buildMessageCard() {
    final name =
        _message.authorName.isEmpty
            ? (_isMine ? '我' : 'Ta')
            : _message.authorName;
    final opened = !_isMine || _message.isRead;
    final readColor = opened ? AppColors.success : AppColors.textSecondary;
    final emotion = _message.emotionTag;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.sand,
                child: Text(
                  name.characters.first,
                  style: AppTextStyles.cardTitle,
                ),
              ),
              const SizedBox(width: AppTextStyles.spacingS),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: AppTextStyles.cardTitle),
                    Text(
                      formatMessageTime(_message.createTime),
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTextStyles.spacingS),
              Icon(
                opened ? Icons.check_circle_outline : Icons.circle_outlined,
                size: 16,
                color: readColor,
              ),
              const SizedBox(width: AppTextStyles.spacingXS),
              Text(
                _message.isRead ? '已读' : (_isMine ? '未读' : '已拆封'),
                style: AppTextStyles.navLabel.copyWith(color: readColor),
              ),
            ],
          ),
          if (_message.content.isNotEmpty) ...[
            const SizedBox(height: AppTextStyles.spacingM),
            Text(
              _message.content,
              style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
            ),
          ],
          if (_message.images.isNotEmpty) ...[
            const SizedBox(height: AppTextStyles.spacingM),
            Wrap(
              spacing: AppTextStyles.spacingS,
              runSpacing: AppTextStyles.spacingS,
              children: [
                for (final url in _message.images)
                  MessageImageThumbnail.network(url),
              ],
            ),
          ],
          if (emotion != null && emotion.isNotEmpty) ...[
            const SizedBox(height: AppTextStyles.spacingS),
            Text(emotion, style: AppTextStyles.navLabel),
          ],
        ],
      ),
    );
  }

  Widget _buildReplyCard() {
    final author = _message.replyAuthorName;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('回应', style: AppTextStyles.cardTitle),
          const SizedBox(height: AppTextStyles.spacingS),
          Text(
            author == null || author.isEmpty ? (_isMine ? 'Ta' : '我') : author,
            style: AppTextStyles.navLabel,
          ),
          Text(
            _message.replyContent!,
            style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildReplyForm() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('回应留言', style: AppTextStyles.cardTitle),
          TextField(
            controller: _replyController,
            autofocus: true,
            readOnly: _busy,
            minLines: 1,
            maxLines: 3,
            maxLength: 200,
            style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: '写下你的回应…',
              hintStyle: AppTextStyles.body.copyWith(
                color: const Color(0xff948892),
              ),
              counterStyle: AppTextStyles.caption.copyWith(
                color: const Color(0xff887882),
              ),
            ),
          ),
          const SizedBox(height: AppTextStyles.spacingS),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: '取消',
                  size: AppButtonSize.medium,
                  variant: AppButtonVariant.ghost,
                  onPressed:
                      _busy
                          ? null
                          : () {
                            _replyController.clear();
                            setState(() => _writingReply = false);
                          },
                ),
              ),
              const SizedBox(width: AppTextStyles.spacingS),
              Expanded(
                child: AppButton(
                  label: '发送回应',
                  size: AppButtonSize.medium,
                  loading: _busy,
                  onPressed: _submitReply,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    if (!_isMine) {
      if (_writingReply) return _buildReplyForm();
      return AppButton(
        label: '回应',
        icon: Icons.reply,
        size: AppButtonSize.medium,
        expand: true,
        onPressed: () => setState(() => _writingReply = true),
      );
    }
    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: '编辑',
            icon: Icons.edit_outlined,
            size: AppButtonSize.medium,
            variant: AppButtonVariant.secondary,
            onPressed: _busy ? null : _editMessage,
          ),
        ),
        const SizedBox(width: AppTextStyles.spacingS),
        Expanded(
          child: AppButton(
            label: '删除',
            icon: Icons.delete_outline,
            size: AppButtonSize.medium,
            variant: AppButtonVariant.danger,
            onPressed: _busy ? null : _deleteMessage,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: !_busy,
      onPopInvokedWithResult: (popped, _) {
        if (popped && !_isMine && _receiptTimer?.isActive == true) {
          unawaited(_checkReceipt(widget.onMessageChanged));
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.homeNight,
        body: Stack(
          children: [
            // 背景：与主页场景共用的夜色背景层。
            const HomeSceneBackground(),
            SafeArea(
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTextStyles.spacingM,
              ),
              children: [
                AppPageHeader(
                  title: '留言详情',
                  bottomGap: AppTextStyles.spacingM,
                  onBack: () {
                    if (!_busy) Navigator.of(context).pop(_changed);
                  },
                ),
                if (_loading)
                  const AppStateView.loading(
                    message: '正在打开留言…',
                    onDark: true,
                  )
                else if (_loadError != null)
                  AppStateView.error(
                    message: _loadError,
                    onRetry: _loadMessage,
                    onDark: true,
                  )
                else ...[
                  IgnorePointer(ignoring: _busy, child: _buildMessageCard()),
                  if (_message.hasReply && _message.replyContent != null) ...[
                    const SizedBox(height: AppTextStyles.spacingM),
                    _buildReplyCard(),
                  ],
                  const SizedBox(height: AppTextStyles.spacingM),
                  _buildActions(),
                ],
                const SizedBox(height: AppTextStyles.spacingL),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }
}

String formatMessageTime(int timestamp) {
  final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
  final day =
      DateUtils.isSameDay(date, DateTime.now())
          ? '今天'
          : '${date.month}月${date.day}日';
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$day $hour:$minute';
}

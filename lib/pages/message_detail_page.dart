import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lome/models/message_model.dart';
import 'package:lome/pages/message_editor_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/services/message_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_motion.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_dialog.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/app_toast.dart';

class MessageDetailPage extends StatefulWidget {
  const MessageDetailPage({
    super.key,
    required this.message,
    this.isMine,
    this.paper = MessagePaper.light,
    this.unfoldOnOpen = false,
    this.onMessageChanged,
    this.onOpened,
  });

  final Message message;
  final bool? isMine;
  final MessagePaper paper;
  final bool unfoldOnOpen;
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
    return MessagePaperNote(
      message: _message,
      author: name,
      isMine: _isMine,
      detail: true,
      paper: widget.paper,
      unfoldOnOpen: widget.unfoldOnOpen,
    );
  }

  Widget _buildReplyCard() {
    final author = _message.replyAuthorName;
    return AppCard(
      color: AppColors.surfaceSheet,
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
      color: AppColors.surfaceSheet,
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
      // AppToast 需要当前层的 Scaffold，否则提示会被弹窗遮住。
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(children: [const ModalBarrier(), _buildDialog()]),
      ),
    );
  }

  Widget _buildDialog() {
    final ready = !_loading && _loadError == null;
    return Dialog(
      elevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(AppTextStyles.spacingM),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 352),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                // 输入和发送后都让最近的回应保持在可见区域。
                reverse: _writingReply || _changed,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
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
                      IgnorePointer(
                        ignoring: _busy,
                        child: _buildMessageCard(),
                      ),
                      if (_message.hasReply &&
                          _message.replyContent != null) ...[
                        const SizedBox(height: AppTextStyles.spacingM),
                        _buildReplyCard(),
                      ],
                      if (_writingReply) ...[
                        const SizedBox(height: AppTextStyles.spacingM),
                        _buildReplyForm(),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            if (!_writingReply) ...[
              const SizedBox(height: AppTextStyles.spacingM),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppButton(
                    label: '关闭',
                    foregroundColor: AppColors.homeBackdrop,
                    variant: AppButtonVariant.ghost,
                    size: AppButtonSize.medium,
                    onPressed:
                        _busy
                            ? null
                            : () => Navigator.of(context).pop(_changed),
                  ),
                  if (ready) ...[
                    const SizedBox(width: AppTextStyles.spacingS),
                    Expanded(child: _buildActions()),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 列表和详情共用同一张卡纸。拆封前不构建正文和附件。
class MessagePaperNote extends StatelessWidget {
  const MessagePaperNote({
    super.key,
    required this.message,
    required this.author,
    required this.paper,
    required this.isMine,
    this.detail = false,
    this.sealed = false,
    this.unfoldOnOpen = false,
  });

  final Message message;
  final String author;
  final MessagePaper paper;
  final bool isMine;
  final bool detail;
  final bool sealed;
  final bool unfoldOnOpen;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 352),
        child: MessagePaper.withShadow(
          LayoutBuilder(
            builder: (context, bounds) {
              final width = bounds.maxWidth;
              if (sealed) {
                return Stack(
                  children: [
                    // 预载同款展开纸面，避免第一次拆封时等待 SVG 解码。
                    Positioned.fill(child: Offstage(child: paper.sheet())),
                    Positioned.fill(child: paper.sheet(folded: true)),
                    _cover(width * 688 / 1025),
                  ],
                );
              }
              return _opened(
                width,
                animate:
                    unfoldOnOpen && !MediaQuery.disableAnimationsOf(context),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _opened(double width, {required bool animate}) {
    final previewHeight = width * .8;
    // 对折后圆贴纸露在纸边外面，不计入两半纸的高度。
    final folded = width * 688 / 1025;
    final pin = width * 74 / 1025;
    final upper = _panel(
      top: true,
      child: _heading(detail ? folded : previewHeight * paper.fold),
    );
    final lower = _panel(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          minHeight: detail ? folded - pin : previewHeight * (1 - paper.fold),
        ),
        padding:
            detail
                ? const EdgeInsets.fromLTRB(24, 12, 24, 18)
                : const EdgeInsets.fromLTRB(24, 18, 24, 26),
        alignment: Alignment.centerLeft,
        child: _body(detail ? width / 4 : 60),
      ),
    );
    if (!animate) {
      return Column(mainAxisSize: MainAxisSize.min, children: [upper, lower]);
    }

    // 纸背套用列表封面，裁掉贴纸，让它留在固定的上半张。
    final cover = ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(top: -pin, child: paper.sheet(folded: true)),
          _cover(0),
        ],
      ),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.fast + AppMotion.slow,
      child: lower,
      builder: (context, t, body) {
        // 弹窗先升起，折边从上方转过 180°。经过侧面时，纸背换成正文。
        final angle = math.pi * const Interval(.2, 1).transform(t);
        final back = angle < math.pi / 2;
        // 正反面共用一条折痕。纸面越接近侧立，受光越少，始终不透底。
        Widget turnFace(Widget face) => Transform(
          alignment: back ? Alignment.bottomCenter : Alignment.topCenter,
          transform:
              Matrix4.identity()
                ..setEntry(3, 2, -.00026)
                ..rotateX(back ? -angle : math.pi - angle),
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(
              AppColors.homeBackdrop.withValues(alpha: .24 * math.sin(angle)),
              BlendMode.srcATop,
            ),
            child: face,
          ),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                upper,
                if (back) Positioned.fill(top: pin, child: turnFace(cover)),
              ],
            ),
            Align(
              alignment: Alignment.topCenter,
              heightFactor: AppMotion.standard.transform(t),
              child: IgnorePointer(
                ignoring: t < 1,
                child: Visibility(
                  visible: !back,
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: turnFace(body!),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _heading(double minHeight) {
    final tag = message.emotionTag;
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      alignment: Alignment.center,
      padding: const EdgeInsets.fromLTRB(24, 56, 24, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _signature(),
          if (tag != null && tag.isNotEmpty) ...[
            const SizedBox(height: AppTextStyles.spacingS),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  messageEmotions[tag] ?? Icons.label_outline_rounded,
                  size: 18,
                  color: paper.muted,
                ),
                const SizedBox(width: AppTextStyles.spacingXS),
                Flexible(
                  child: Text(
                    tag,
                    style: AppTextStyles.navLabel.copyWith(color: paper.muted),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // 沿原稿折痕裁出上、下半张，正文或照片撑高卡纸也不会压到折痕。
  Widget _panel({required bool top, required Widget child}) {
    return Stack(
      children: [
        Positioned.fill(
          child: FittedBox(
            // 固定上半张的贴纸比例，下半张跟随图文高度，保留底部圆角。
            fit: detail && !top ? BoxFit.fill : BoxFit.cover,
            alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
            clipBehavior: Clip.hardEdge,
            child: ClipRect(
              child: Align(
                alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
                heightFactor: top ? paper.fold : 1 - paper.fold,
                child: paper.sheet(),
              ),
            ),
          ),
        ),
        if (top)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Divider(
              height: 1,
              thickness: 1,
              color: paper.ink.withValues(alpha: .12),
            ),
          ),
        child,
      ],
    );
  }

  Widget _cover(double height) {
    return Container(
      constraints: BoxConstraints(minHeight: height),
      alignment: Alignment.center,
      padding: EdgeInsets.fromLTRB(24, detail ? 24 : 44, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline_rounded, size: 19, color: paper.ink),
              const SizedBox(width: AppTextStyles.spacingS),
              Flexible(
                child: Text(
                  '点击拆开留言',
                  style: AppTextStyles.cardTitle.copyWith(
                    color: paper.ink,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTextStyles.spacingS),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                formatMessageTime(message.createTime),
                style: AppTextStyles.caption.copyWith(color: paper.muted),
              ),
              if (message.images.isNotEmpty) ...[
                const SizedBox(width: AppTextStyles.spacingS),
                Icon(
                  Icons.photo_library_outlined,
                  size: 14,
                  color: paper.muted,
                ),
                const SizedBox(width: AppTextStyles.spacingXS),
                Text(
                  '${message.images.length} 张',
                  style: AppTextStyles.caption.copyWith(color: paper.muted),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _signature() {
    final opened = !isMine || message.isRead;
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: paper.ink.withValues(alpha: .09),
          child: Text(
            author.characters.first,
            style: AppTextStyles.cardTitle.copyWith(color: paper.ink),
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
                style: AppTextStyles.cardTitle.copyWith(color: paper.ink),
              ),
              Text(
                formatMessageTime(message.createTime),
                style: AppTextStyles.caption.copyWith(color: paper.muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppTextStyles.spacingS),
        if (!isMine && !detail)
          Icon(
            sealed ? Icons.mail_outline : Icons.drafts_outlined,
            color: paper.muted,
            semanticLabel: sealed ? '未读' : '已拆封',
          )
        else ...[
          Icon(
            opened ? Icons.check_circle_outline : Icons.circle_outlined,
            size: 15,
            color: paper.muted,
          ),
          const SizedBox(width: AppTextStyles.spacingXS),
          Text(
            message.isRead ? '已读' : (isMine ? '未读' : '已拆封'),
            style: AppTextStyles.navLabel.copyWith(color: paper.muted),
          ),
        ],
      ],
    );
  }

  Widget _body(double photoSize) {
    final reply = message.replyContent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message.content.isNotEmpty)
          Text(
            message.content,
            maxLines: detail ? null : 2,
            overflow: detail ? null : TextOverflow.ellipsis,
            style: AppTextStyles.body.copyWith(
              fontSize: detail ? 17 : 15,
              height: 1.65,
              color: paper.ink,
            ),
          ),
        if (message.images.isNotEmpty) ...[
          if (message.content.isNotEmpty)
            const SizedBox(height: AppTextStyles.spacingS),
          Wrap(
            spacing: AppTextStyles.spacingS,
            runSpacing: AppTextStyles.spacingS,
            children: [
              for (final url in message.images)
                MessageImageThumbnail.network(url, size: photoSize),
            ],
          ),
        ],
        if (!detail && message.hasReply && reply != null) ...[
          const SizedBox(height: AppTextStyles.spacingS),
          Row(
            children: [
              Icon(Icons.reply, size: 16, color: paper.muted),
              const SizedBox(width: AppTextStyles.spacingXS),
              Expanded(
                child: Text(
                  reply,
                  style: AppTextStyles.body.copyWith(color: paper.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ],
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

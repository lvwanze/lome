import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lome/services/coread_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:uuid/uuid.dart';

class CoreadCirclePage extends StatefulWidget {
  const CoreadCirclePage({
    super.key,
    required this.service,
    required this.bookId,
    required this.title,
  });
  final CoreadService service;
  final String bookId, title;
  @override
  State<CoreadCirclePage> createState() => _CoreadCirclePageState();
}

class _CoreadCirclePageState extends State<CoreadCirclePage>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _items = <String, CircleMessage>{};
  late final Timer _timer;
  String? _date, _cursor, _request;
  bool _busy = false, _failed = false, _active = true;
  Future<void>? _pulling;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_active && ModalRoute.of(context)?.isCurrent == true) _refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _refresh() =>
      _pulling ??= _pull().whenComplete(() => _pulling = null);

  Future<void> _pull() async {
    final seen = <String>{};
    bool restarted = false;
    try {
      while (mounted) {
        late CircleDelta page;
        try {
          page = await widget.service
              .circleSync(widget.bookId, _cursor, date: _date)
              .timeout(const Duration(seconds: 10));
        } on CoreadException catch (e) {
          if (e.code != 13205 || restarted || _cursor == null) rethrow;
          restarted = true;
          _cursor = null;
          seen.clear();
          continue;
        }
        if (!mounted) return;
        if (!page.finish.bothFinished || page.date == null) {
          throw const CoreadException(13208, '等待双方读完');
        }
        _date = page.date;
        if (page.hasMore &&
            (_cursor == page.nextCursor || !seen.add(page.nextCursor!))) {
          throw StateError('游标未前进');
        }
        for (final m in page.items) {
          _items[m.id] = m;
        }
        _cursor = page.nextCursor;
        if (!page.hasMore) break;
      }
      _failed = false;
    } catch (e) {
      if (e is CoreadException &&
          const [4001, 13003, 13201, 13208].contains(e.code)) {
        _items.clear();
        _date = null;
        _cursor = null;
        _request = null;
        if (mounted) _input.clear();
      }
      _failed = true;
    }
    if (mounted) setState(() {});
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    final date = _date;
    if (_busy || text.isEmpty || date == null) return;
    setState(() => _busy = true);
    try {
      await widget.service
          .sendCircle(
            widget.bookId,
            text,
            _request ??= const Uuid().v4(),
            date: date,
          )
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      _request = null;
      _input.clear();
      await _pulling;
      if (mounted) await _refresh();
    } catch (_) {
      if (mounted) AppToast.error(context, '发送未确认，点发送重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows =
        _items.values.toList()..sort((a, b) {
          final order = b.time.compareTo(a.time);
          return order == 0 ? b.id.compareTo(a.id) : order;
        });
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          '读书会 · ${widget.title}',
          style: AppTextStyles.title,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_date != null)
              Text(
                '读书会日期 · $_date',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            if (_failed && rows.isNotEmpty)
              AppButton(
                label: '同步失败，点此重试',
                onPressed: _refresh,
                size: AppButtonSize.small,
              ),
            Expanded(
              child:
                  rows.isEmpty
                      ? _failed
                          ? AppStateView.error(
                            message: '暂时无法同步读书会',
                            onRetry: _refresh,
                          )
                          : _cursor == null
                          ? const AppStateView.loading()
                          : const AppStateView.empty(
                            message: '两个人都读完了，聊聊喜欢的段落吧',
                          )
                      : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        itemCount: rows.length,
                        itemBuilder: (_, i) {
                          final m = rows[i];
                          final bot = m.agent;
                          return Align(
                            alignment:
                                bot
                                    ? Alignment.centerLeft
                                    : Alignment.centerRight,
                            child: FractionallySizedBox(
                              widthFactor: .88,
                              child: Container(
                                margin: const EdgeInsets.only(top: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color:
                                      bot
                                          ? AppColors.surfaceGlass
                                          : AppColors.babyBlue.withValues(
                                            alpha: .65,
                                          ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      bot
                                          ? (m.fallback
                                              ? '汤圆 · 模板回应'
                                              : '汤圆 · AI 生成，仅供参考')
                                          : m.author,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      m.text,
                                      style: AppTextStyles.body.copyWith(
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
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
                      style: AppTextStyles.body,
                      controller: _input,
                      enabled: !_busy && _date != null,
                      maxLines: 3,
                      minLines: 1,
                      onChanged: (_) => _request = null,
                      decoration: const InputDecoration(hintText: '分享读完的感受…'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  AppButton(
                    label: '发送',
                    onPressed: _date == null ? null : _send,
                    loading: _busy,
                    size: AppButtonSize.small,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:lome/services/coread_service.dart';
import 'package:lome/services/coread_session.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'package:lome/widgets/app_toast.dart';
import 'package:uuid/uuid.dart';

/// F6.3 仅持有当前阅读会话的输入。切换段落或可见性时，草稿与重试键分别保留。
class CoreadAnnotationPanel extends StatefulWidget {
  const CoreadAnnotationPanel({super.key, required this.session});
  final ReadingSession session;
  @override
  State<CoreadAnnotationPanel> createState() => _CoreadAnnotationPanelState();
}

class _CoreadAnnotationPanelState extends State<CoreadAnnotationPanel> {
  final focus = FocusNode();
  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  final drafts = <(String, EntryKind, String?), String>{};
  final keys = <(String, EntryKind, String?), String>{};
  final selected = <String, String>{};
  EntryKind kind = EntryKind.comment;
  bool busy = false;
  int sentCount = 0;

  @override
  void initState() {
    super.initState();
    widget.session.ensureLoaded();
  }

  @override
  void didUpdateWidget(CoreadAnnotationPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      widget.session.ensureLoaded();
      drafts.clear();
      selected.clear();
      keys.clear();
      busy = false;
      kind = EntryKind.comment;
    }
  }

  Future<void> _send() async {
    if (busy) return;
    final session = widget.session;
    final key = (
      session.anchor,
      kind,
      kind == EntryKind.question ? selected[session.anchor] : null,
    );
    final text = drafts[key]?.trim() ?? '';
    if (text.isEmpty) {
      AppToast.info(context, '请先写点内容');
      return;
    }
    setState(() => busy = true);
    final id = keys.putIfAbsent(key, () => const Uuid().v4());
    try {
      await session.submit(key.$1, key.$2, text, id, summonId: key.$3);
      if (!mounted || session != widget.session) return;
      drafts.remove(key);
      keys.remove(key);
      sentCount++;
    } catch (_) {
      if (mounted && session == widget.session) {
        AppToast.error(context, '未确认保存，已保留草稿，请重试');
      }
    } finally {
      if (mounted && session == widget.session) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (_, child) {
      final s = widget.session;
      final key = (
        s.anchor,
        kind,
        kind == EntryKind.question ? selected[s.anchor] : null,
      );
      final asking = kind == EntryKind.question;
      final private = kind == EntryKind.note;
      final entries =
          s
              .at(s.anchor)
              .where(
                (e) =>
                    private
                        ? e.kind == EntryKind.note
                        : e.kind != EntryKind.note,
              )
              .toList();
      final met =
          !private &&
          entries
                  .where((e) => e.kind == EntryKind.comment)
                  .map((e) => e.authorId)
                  .toSet()
                  .length >
              1;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in EntryKind.values)
                AppButton(
                  label: switch (type) {
                    EntryKind.comment => '共享批注',
                    EntryKind.note => '私有笔记',
                    EntryKind.question => '召唤汤圆',
                  },
                  variant:
                      kind == type
                          ? AppButtonVariant.primary
                          : AppButtonVariant.ghost,
                  size: AppButtonSize.small,
                  onPressed:
                      busy
                          ? null
                          : () => setState(() {
                            kind = type;
                            if (type == EntryKind.question) {
                              selected.remove(s.anchor);
                            }
                          }),
                ),
            ],
          ),
          const SizedBox(height: AppTextStyles.spacingM),
          Text(
            private
                ? '仅自己可见 · 授权后 agent 可获取，仅用于选题'
                : asking
                ? (key.$3 == null ? '问问汤圆 · 双方可见' : '继续追问 · 双方可见')
                : '这段批注双方可见',
            style: AppTextStyles.body,
          ),
          TextFormField(
            key: ValueKey((s, key, sentCount)),
            style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
            focusNode: focus,
            initialValue: drafts[key] ?? '',
            enabled: !busy,
            maxLength: asking ? 300 : null,
            minLines: 1,
            maxLines: 4,
            onChanged: (value) {
              drafts[key] = value;
              keys.remove(key);
            },
            decoration: InputDecoration(
              hintText:
                  private
                      ? '写下自己的想法'
                      : asking
                      ? '想问汤圆什么？'
                      : '在这段旁边写点什么…',
            ),
          ),
          const SizedBox(height: 12),
          AppButton(
            label:
                private
                    ? '保存笔记'
                    : asking
                    ? '发送问题'
                    : '发表批注',
            loading: busy,
            onPressed: _send,
            size: AppButtonSize.medium,
          ),
          const SizedBox(height: 16),
          if (met) Text('你们在这段相遇了', style: AppTextStyles.navLabel),
          if (entries.isEmpty && s.initialLoading)
            const AppStateView.loading()
          else if (entries.isEmpty && !s.failed)
            AppStateView.empty(message: private ? '本段还没有笔记' : '本段还没有批注'),
          for (final entry in entries) ...[
            ReadingEntryTile(
              entry: entry,
              firstAuthorId: s.service.firstAuthorId,
            ),
            if (entry.kind == EntryKind.question &&
                entry.authorId == s.service.viewerId)
              Align(
                alignment: Alignment.centerRight,
                child: AppButton(
                  label: '继续追问',
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.small,
                  onPressed:
                      busy
                          ? null
                          : () {
                            setState(() {
                              selected[s.anchor] = entry.summonId!;
                              kind = EntryKind.question;
                            });
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) focus.requestFocus();
                            });
                          },
                ),
              ),
          ],
        ],
      );
    },
  );
}

class ReadingEntryTile extends StatelessWidget {
  const ReadingEntryTile({
    super.key,
    required this.entry,
    required this.firstAuthorId,
  });
  final ReadingEntry entry;
  final String firstAuthorId;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    if (e.kind == EntryKind.note) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Text(
          '仅自己 · ${e.text}',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textSecondary,
            decoration: TextDecoration.underline,
            decorationColor: AppColors.secondary,
            height: 1.7,
          ),
        ),
      );
    }
    final question = e.kind == EntryKind.question;
    final color =
        e.authorId == firstAuthorId
            ? AppColors.babyBlue
            : Color.alphaBlend(
              AppColors.gold.withValues(alpha: 0.24),
              AppColors.background,
            );
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color:
            question ? AppColors.surfaceGlass : color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question ? '汤圆问答 · ${e.authorName}' : e.authorName,
            style: AppTextStyles.navLabel,
          ),
          const SizedBox(height: 4),
          if (!question)
            Text(
              e.text,
              style: AppTextStyles.body.copyWith(color: AppColors.textPrimary),
            )
          else
            for (final turn in e.turns) ...[
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .85),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    turn.q,
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text('汤圆  ${turn.a}', style: AppTextStyles.body),
              ),
            ],
          if (question) Text('AI 生成，仅供参考', style: AppTextStyles.caption),
        ],
      ),
    );
  }
}

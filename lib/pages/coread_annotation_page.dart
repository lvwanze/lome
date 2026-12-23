import 'package:flutter/material.dart';
import 'package:lome/services/coread_book.dart';
import 'package:lome/services/coread_service.dart';
import 'package:lome/services/coread_session.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/coread_widgets.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_dialog.dart';
import 'package:lome/widgets/app_toast.dart';

/// 阅读器接入前的批注定位页，不负责正文排版或翻页。
class CoreadAnnotationPage extends StatefulWidget {
  const CoreadAnnotationPage({
    super.key,
    required this.book,
    required this.service,
  });
  final ReadingBook book;
  final CoreadService service;
  @override
  State<CoreadAnnotationPage> createState() => _CoreadAnnotationPageState();
}

class _CoreadAnnotationPageState extends State<CoreadAnnotationPage> {
  late ReadingSession session = ReadingSession(widget.book, widget.service);
  bool finishing = false;

  @override
  void didUpdateWidget(CoreadAnnotationPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.book != widget.book || oldWidget.service != widget.service) {
      session.dispose();
      session = ReadingSession(widget.book, widget.service);
      finishing = false;
    }
  }

  Future<void> _finish() async {
    if (finishing) return;
    final current = session;
    setState(() => finishing = true);
    try {
      final confirmed = await AppDialog.confirm(
        context,
        title: '把这本书标记为读完？',
        content: '这本书会移到双方书架的「读完」栏，已有批注会保留。',
        confirmText: '确认读完',
      );
      if (!confirmed || !mounted || current != session) return;
      await current.service
          .finish(current.book.id)
          .timeout(const Duration(seconds: 10));
      if (mounted && current == session) Navigator.pop(context, true);
    } catch (_) {
      if (mounted && current == session) {
        AppToast.error(context, '暂时无法标记读完，请重试');
      }
    } finally {
      if (mounted && current == session) setState(() => finishing = false);
    }
  }

  @override
  void dispose() {
    session.dispose();
    super.dispose();
  }

  void _select(ReadingPosition p) {
    FocusScope.of(context).unfocus();
    session.select(p);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      title: Text(
        widget.book.title,
        style: AppTextStyles.title,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        if (widget.book.status == BookStatus.reading)
          AppButton(
            label: '读完了',
            size: AppButtonSize.small,
            variant: AppButtonVariant.ghost,
            onPressed: finishing ? null : _finish,
          ),
        const SizedBox(width: 16),
      ],
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CoreadBadge(session: session, onJump: _select),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: session,
              builder: (_, child) {
                final pos = session.position;
                final chapters = widget.book.chapters;
                final chapter = chapters[pos.chapter];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButton<int>(
                      value: pos.chapter,
                      isExpanded: true,
                      items: [
                        for (var i = 0; i < chapters.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              chapters[i].title,
                              style: AppTextStyles.cardTitle,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (i) {
                        if (i != null) _select((chapter: i, paragraph: 0));
                      },
                    ),
                    Row(
                      children: [
                        AppButton(
                          label: '上一段',
                          size: AppButtonSize.small,
                          onPressed:
                              pos.paragraph == 0
                                  ? null
                                  : () => _select((
                                    chapter: pos.chapter,
                                    paragraph: pos.paragraph - 1,
                                  )),
                        ),
                        Expanded(
                          child: Text(
                            '第 ${pos.paragraph + 1} 段 / 共 ${chapter.paragraphs.length} 段',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.body,
                          ),
                        ),
                        AppButton(
                          label: '下一段',
                          size: AppButtonSize.small,
                          onPressed:
                              pos.paragraph + 1 == chapter.paragraphs.length
                                  ? null
                                  : () => _select((
                                    chapter: pos.chapter,
                                    paragraph: pos.paragraph + 1,
                                  )),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      chapter.paragraphs[pos.paragraph],
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            CoreadAnnotationPanel(session: session),
          ],
        ),
      ),
    ),
  );
}

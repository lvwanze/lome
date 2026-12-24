import 'package:flutter/material.dart';
import 'package:lome/services/coread_api.dart';
import 'package:lome/services/coread_book.dart';
import 'package:lome/services/coread_service.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_state_view.dart';
import 'coread_create_page.dart';
import 'coread_annotation_page.dart';

typedef CoreadReaderBuilder = Widget Function(ReadingBook, CoreadService);

/// 正式入口只使用当前账号，鉴权失败也不会切换到演示数据。
class CoreadBookshelfPage extends StatefulWidget {
  const CoreadBookshelfPage({super.key, this.readerBuilder});
  final CoreadReaderBuilder? readerBuilder;

  @override
  State<CoreadBookshelfPage> createState() => _CoreadBookshelfPageState();
}

class _CoreadBookshelfPageState extends State<CoreadBookshelfPage> {
  late Future<CoreadApi> connection = CoreadApi.current();

  @override
  Widget build(BuildContext context) => FutureBuilder<CoreadApi>(
    future: connection,
    builder: (_, snapshot) {
      final api = snapshot.data;
      if (api != null) {
        return CoreadShelfPage(
          service: api,
          readerBuilder: widget.readerBuilder,
        );
      }
      final error = snapshot.error;
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text('共读书架', style: AppTextStyles.title)),
        body:
            error == null
                ? const AppStateView.loading()
                : AppStateView.error(
                  message: error is CoreadException ? error.message : '书架暂时不可用',
                  onRetry:
                      () => setState(() => connection = CoreadApi.current()),
                ),
      );
    },
  );
}

class CoreadShelfPage extends StatefulWidget {
  const CoreadShelfPage({
    super.key,
    required this.service,
    this.demo = false,
    this.readerBuilder,
  });
  final CoreadReaderBuilder? readerBuilder;
  factory CoreadShelfPage.demo() =>
      CoreadShelfPage(service: DemoReadingRoom().client(), demo: true);
  final CoreadService service;
  final bool demo;
  @override
  State<CoreadShelfPage> createState() => _CoreadShelfPageState();
}

class _CoreadShelfPageState extends State<CoreadShelfPage>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  late Future<List<ReadingBook>> books;
  bool opening = false;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: BookStatus.values.length, vsync: this);
    books = _load();
  }

  Future<List<ReadingBook>> _load() =>
      widget.service.books().timeout(const Duration(seconds: 10));

  @override
  void didUpdateWidget(CoreadShelfPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service) {
      tabs.index = 0;
      books = _load();
    }
  }

  void _reload() {
    setState(() {
      books = _load();
    });
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  Future<void> _open([ReadingBook? book]) async {
    if (opening) return;
    opening = true;
    try {
      final source = widget.service;
      final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder:
              (_) =>
                  book == null
                      ? CoreadCreatePage(service: widget.service)
                      : widget.readerBuilder?.call(book, widget.service) ??
                          CoreadAnnotationPage(
                            book: book,
                            service: widget.service,
                          ),
        ),
      );
      if (!mounted || source != widget.service) return;
      if (changed == true) tabs.animateTo(book == null ? 0 : 1);
      _reload();
    } finally {
      opening = false;
    }
  }

  Widget _shelf(List<ReadingBook> rows) {
    if (rows.isEmpty) {
      return const AppStateView.empty(
        message: '这里还没有书',
        icon: Icons.auto_stories_outlined,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, i) {
        final book = rows[i];
        final last = book.locate(widget.service.lastAnchor(book.id));
        return Material(
          color: AppColors.surfaceGlass,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            onTap: () => _open(book),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            leading: Container(
              width: 44,
              height: 56,
              decoration: BoxDecoration(
                color:
                    [
                      AppColors.babyBlue,
                      AppColors.primarySoft,
                      AppColors.sageSoft,
                    ][i % 3],
                borderRadius: BorderRadius.circular(7),
                border: const Border(
                  left: BorderSide(color: AppColors.shadow, width: 4),
                ),
              ),
              child: const Icon(
                Icons.auto_stories_outlined,
                color: AppColors.textPrimary,
              ),
            ),
            title: Text(
              book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.title,
            ),
            subtitle: Text(
              '${book.author.isEmpty ? '佚名' : book.author}  ·  ${book.status == BookStatus.finished
                  ? '进入读书会'
                  : book.myFinished
                  ? '等对方读完'
                  : last == null
                  ? '共 ${book.chapters.length} 章'
                  : '读到第 ${last.chapter + 1} 章'}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body,
            ),
            trailing: const Icon(
              Icons.chevron_right,
              color: AppColors.secondary,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      title: Text('共读书架', style: AppTextStyles.title),
      actions: [
        AppButton(
          label: '加书',
          icon: Icons.add,
          size: AppButtonSize.small,
          onPressed: () => _open(),
        ),
        const SizedBox(width: 16),
      ],
      bottom: TabBar(
        controller: tabs,
        labelColor: AppColors.textPrimary,
        indicatorColor: AppColors.accentBlue,
        tabs: const [Tab(text: '在读'), Tab(text: '读完'), Tab(text: '归档')],
      ),
    ),
    body: Column(
      children: [
        if (widget.demo)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text('本地演示 · 内容不会上传，退出书架后清空', style: AppTextStyles.body),
          ),
        Expanded(
          child: FutureBuilder<List<ReadingBook>>(
            future: books,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const AppStateView.loading();
              }
              if (snapshot.hasError) {
                return AppStateView.error(message: '书架加载失败', onRetry: _reload);
              }

              return TabBarView(
                controller: tabs,
                children: [
                  for (final status in BookStatus.values)
                    _shelf(
                      snapshot.data!.where((b) => b.status == status).toList(),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

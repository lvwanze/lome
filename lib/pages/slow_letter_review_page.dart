import 'package:flutter/material.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/styles/app_text_styles.dart';
import 'package:lome/widgets/app_state_view.dart';

/// F2.2 可直接传入已获双方授权的 letter_review 条目，不缓存慢信原文。
class SlowLetterReview {
  const SlowLetterReview({
    required this.summary,
    required this.topics,
    required this.question,
  });
  final String summary;
  final List<({String name, int count})> topics;
  final String question;

  factory SlowLetterReview.fromRecord(Map<String, dynamic> record) {
    if (record['type'] != 'letter_review') throw const FormatException('非慢信回顾');
    final detail = record['detail'] as Map<String, dynamic>;
    return SlowLetterReview(
      summary: record['summary'] as String,
      topics: [
        for (final item in detail['topics'] as List)
          (name: item['name'] as String, count: item['count'] as int),
      ],
      question: detail['question'] as String,
    );
  }
}

Future<SlowLetterReview?> _unavailable() async => null;

Future<SlowLetterReview?> _sample() async => const SlowLetterReview(
  summary: '这一阶段的慢信',
  topics: [(name: '旅行', count: 3), (name: '日常小事', count: 2)],
  question: '下一次想去哪儿？',
);

class SlowLetterReviewPage extends StatefulWidget {
  const SlowLetterReviewPage({super.key, required this.load}) : demo = false;

  /// 由记录模块提供当前关系下已获授权的条目。没有可见条目时返回空态。
  factory SlowLetterReviewPage.fromRecords({
    Key? key,
    required Future<Map<String, dynamic>?> Function() loadRecord,
  }) => SlowLetterReviewPage(
    key: key,
    load: () async {
      final record = await loadRecord();
      return record == null ? null : SlowLetterReview.fromRecord(record);
    },
  );

  const SlowLetterReviewPage.unavailable({super.key})
    : load = _unavailable,
      demo = false;
  const SlowLetterReviewPage.demo({super.key}) : load = _sample, demo = true;
  final Future<SlowLetterReview?> Function() load;
  final bool demo;

  @override
  State<SlowLetterReviewPage> createState() => _SlowLetterReviewPageState();
}

class _SlowLetterReviewPageState extends State<SlowLetterReviewPage> {
  late Future<SlowLetterReview?> result = _load();

  @override
  void didUpdateWidget(SlowLetterReviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.load != oldWidget.load) result = _load();
  }

  Future<SlowLetterReview?> _load() =>
      Future.sync(widget.load).timeout(const Duration(seconds: 10));

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      title: Text('汤圆的记录', style: AppTextStyles.title),
    ),
    body: SafeArea(
      child: FutureBuilder<SlowLetterReview?>(
        future: result,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const AppStateView.loading();
          }
          if (snapshot.hasError) {
            return AppStateView.error(
              message: '暂时无法读取回顾',
              onRetry: () {
                setState(() {
                  result = _load();
                });
              },
            );
          }
          final review = snapshot.data;
          if (review == null) {
            return const AppStateView.empty(message: '暂时没有可查看的慢信回顾');
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (widget.demo)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text('示例回顾 · 未读取真实信件', style: AppTextStyles.body),
                ),
              Material(
                color: AppColors.surfaceGlass,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  key: ObjectKey(review),
                  initiallyExpanded: false,
                  shape: const Border(),
                  iconColor: AppColors.secondary,
                  title: Text(review.summary, style: AppTextStyles.cardTitle),
                  subtitle: Text('慢信 · 阶段回顾', style: AppTextStyles.navLabel),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final topic in review.topics)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          '${topic.name} · ${topic.count} 次',
                          style: AppTextStyles.body,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(review.question, style: AppTextStyles.title),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

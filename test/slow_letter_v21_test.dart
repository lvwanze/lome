import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lome/pages/slow_letter_editor_page.dart';
import 'package:lome/pages/slow_letter_review_page.dart';
import 'package:lome/pages/slow_message_home_page.dart';
import 'package:lome/utils/app_constants.dart';
import 'package:lome/widgets/slow_letter_sent.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response reply(Map<String, Object?> data, {int code = 0}) => http.Response(
  jsonEncode({
    'code': code,
    'message': code == 0 ? 'ok' : '提交失败',
    'data': data,
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  var requests = 0;
  var failSend = false;
  Completer<void>? pending;
  final keys = <String>[];
  final client = MockClient((request) async {
    switch (request.url.path) {
      case '/api/v1/user/me':
        return reply({
          'nickname': '阿澄',
          'partnerNickname': '小屿',
          'isBound': true,
          'partnerId': 'b',
        });
      case '/api/v1/letters/list':
        return reply({'items': [], 'hasMore': false});
      case '/api/v1/letters/overview':
        return reply({'counts': <String, int>{}});
      case '/api/v1/letters/send':
        keys.add(jsonDecode(request.body)['clientRequestId']);
        requests++;
        await pending?.future;
        if (failSend) return reply({}, code: 12004);
        return reply({'letterId': 'letter1', 'letterNo': 'MX 01'});
      default:
        fail('未预期的请求 ${request.url.path}');
    }
  });

  setUp(() {
    requests = 0;
    keys.clear();
    pending = null;
    failSend = false;
    SharedPreferences.setMockInitialValues({AppConstants.tokenKey: 'test'});
    FlutterSecureStorage.setMockInitialValues({
      'lome_slow_letter_draft_v1': jsonEncode({
        'title': '写给春天',
        'recipientLabel': '小屿',
        'content': '今天起风了。' * 40,
        'arriveAt':
            DateTime.now().add(const Duration(days: 3)).toIso8601String(),
      }),
    });
  });

  Future<void> send(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SlowMessageHomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('写一封信'));
    await tester.pumpAndSettle();
    expect(find.byType(SlowLetterEditorPage), findsOneWidget);
    final button = find.text('寄出');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认寄出'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
  }

  for (final skip in [false, true]) {
    testWidgets('寄出成功后${skip ? "点按跳过" : "自动播放结束"}只显示一次轻回执，可立即写下一封', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await send(tester);
        expect(requests, 1);
        expect(find.byType(SlowLetterSent), findsOneWidget);
        expect(find.text('汤圆记下了这封信'), findsNothing);
        if (skip) {
          await tester.tap(find.text('点按跳过'));
        } else {
          await tester.pump(const Duration(seconds: 2));
        }
        await tester.pumpAndSettle();
        expect(find.text('汤圆记下了这封信'), findsOneWidget);
        expect(find.byType(SlowLetterEditorPage), findsNothing);
        await tester.tap(find.text('写一封信'));
        await tester.pumpAndSettle();
        expect(find.byType(SlowLetterEditorPage), findsOneWidget);
        expect(find.text('写给春天'), findsNothing);
        await tester.pump(const Duration(seconds: 3));
        expect(find.text('汤圆记下了这封信'), findsNothing);
        expect(requests, 1);
      }, () => client);
    });
  }

  testWidgets('寄出未确认时返回不会退出，动画中返回只浮一次轻回执', (tester) async {
    pending = Completer<void>();
    await http.runWithClient(() async {
      await send(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(SlowLetterEditorPage), findsOneWidget);
      expect(find.byType(SlowLetterSent), findsNothing);
      pending!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(SlowLetterSent), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('汤圆记下了这封信'), findsOneWidget);
      expect(find.text('写一封信'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(requests, 1);
      expect(find.text('汤圆记下了这封信'), findsNothing);
    }, () => client);
  });

  testWidgets('寄出超时保留原稿和幂等键，重试成功后才播放', (tester) async {
    pending = Completer<void>();
    await http.runWithClient(() async {
      await send(tester);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.byType(SlowLetterEditorPage), findsOneWidget);
      expect(find.byType(SlowLetterSent), findsNothing);
      pending!.complete();
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.text('寄出'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认寄出'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(find.byType(SlowLetterSent), findsOneWidget);
      expect(keys.length, 2);
      expect(keys.first, keys.last);
      await tester.tap(find.text('点按跳过'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
    }, () => client);
  });

  testWidgets('寄出失败保留编辑器，不展示成功回执', (tester) async {
    failSend = true;
    await http.runWithClient(() async {
      await send(tester);
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(find.byType(SlowLetterEditorPage), findsOneWidget);
      expect(find.byType(SlowLetterSent), findsNothing);
      expect(find.text('汤圆记下了这封信'), findsNothing);
      expect(find.textContaining('寄出失败'), findsOneWidget);
    }, () => client);
  });

  testWidgets('慢信首页只展示一行回链，回顾默认收起，可展开后返回', (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: SlowMessageHomePage()));
      await tester.pumpAndSettle();
      expect(find.text('这一阶段的慢信'), findsNothing);
      await tester.tap(find.text('汤圆的记录 · 慢信回顾'));
      await tester.pumpAndSettle();
      expect(find.text('汤圆的记录'), findsOneWidget);
      expect(find.text('旅行 · 3 次'), findsNothing);
      await tester.tap(find.text('这一阶段的慢信'));
      await tester.pumpAndSettle();
      expect(find.text('旅行 · 3 次'), findsOneWidget);
      expect(find.text('下一次想去哪儿？'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('汤圆的记录 · 慢信回顾'), findsOneWidget);
    }, () => client);
  });

  testWidgets('回链优先使用记录模块授权数据，三连点只开一次，详情不渲染信件原文', (tester) async {
    var loads = 0;
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: SlowMessageHomePage(
            reviewBuilder:
                (_) => SlowLetterReviewPage.fromRecords(
                  loadRecord: () async {
                    loads++;
                    return {
                      'type': 'letter_review',
                      'summary': '共同的晚餐',
                      'detail': {
                        'topics': [
                          {'name': '晚餐', 'count': 2},
                        ],
                        'question': '下一餐做什么？',
                        'content': '不应展示的正文',
                      },
                    };
                  },
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final link = tester.getCenter(find.text('汤圆的记录 · 慢信回顾'));
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(link);
      }
      await tester.pumpAndSettle();
      expect(loads, 1);
      expect(find.text('晚餐 · 2 次'), findsNothing);
      await tester.tap(find.text('共同的晚餐'));
      await tester.pumpAndSettle();
      expect(find.text('晚餐 · 2 次'), findsOneWidget);
      expect(find.text('不应展示的正文'), findsNothing);
      expect(find.textContaining('示例回顾'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('写一封信'), findsOneWidget);
    }, () => client);
  });

  testWidgets('未接入记录模块时正式入口不展示示例', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SlowLetterReviewPage.unavailable()),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('示例回顾'), findsNothing);
    expect(find.text('暂时没有可查看的慢信回顾'), findsOneWidget);
  });

  testWidgets('回顾加载失败可重试，未授权时空态不泄露内容', (tester) async {
    var retry = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SlowLetterReviewPage(
          load: () async {
            if (!retry) throw Exception('失败');
            return null;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    retry = true;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('暂时没有可查看的慢信回顾'), findsOneWidget);
  });
}

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lome/pages/slow_letter_editor_page.dart';
import 'package:lome/pages/slow_letter_chat_page.dart';
import 'package:lome/pages/slow_letter_open_page.dart';
import 'package:lome/services/auth_service.dart';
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
      case '/api/v1/letters/content':
        return reply({
          'letterId': 'letter1',
          'relationshipId': 'pair',
          'title': '海边',
          'content': '海风很轻。',
          'viewToken': 'receipt',
        });
      case '/api/v1/letters/read':
        return reply({});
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

  Future<void> login(String uid) async {
    SharedPreferences.setMockInitialValues({
      AppConstants.tokenKey: 'session-$uid',
      AppConstants.userKey: jsonEncode({
        'userId': uid,
        'partnerId': uid == 'a' ? 'b' : 'a',
        'isBound': true,
      }),
    });
    await AuthService.init();
  }

  testWidgets('慢信首页不再显示回顾或深聊入口', (tester) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: SlowMessageHomePage()));
      await tester.pumpAndSettle();
      expect(find.text('汤圆的记录 · 慢信回顾'), findsNothing);
      expect(find.text(LetterChatInvite.prompt), findsNothing);
      expect(find.text('写一封信'), findsOneWidget);
    }, () => client);
  });

  for (final received in [false, true]) {
    testWidgets('读完后只在来信展示邀请，收到来信为 $received', (tester) async {
      await login('a');
      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: SlowLetterOpenPage(
              letterId: 'letter1',
              letterNo: 'MX 01',
              received: received,
            ),
          ),
        );
        expect(find.text(LetterChatInvite.prompt), findsNothing);
        await tester.tap(find.bySemanticsLabel('拆开信封'));
        await tester.pumpAndSettle();
        expect(find.text('海风很轻。'), findsOneWidget);
        expect(
          find.text(LetterChatInvite.prompt),
          received ? findsOneWidget : findsNothing,
        );
        if (!received) return;
        final point = tester.getCenter(find.text(LetterChatInvite.prompt));
        for (var i = 0; i < 3; i++) {
          await tester.tapAt(point);
        }
        await tester.pumpAndSettle();
        for (final text in ['我想去看海', '想和他一起去']) {
          await tester.enterText(find.byType(TextField), text);
          for (var i = 0; i < 3; i++) {
            await tester.tap(find.text('发送'));
          }
          await tester.pumpAndSettle();
          expect(find.text(text), findsOneWidget);
        }
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(LetterChatInvite), findsOneWidget);
        expect(find.text(LetterChatInvite.prompt), findsNothing);
        await tester.tap(find.text('继续和汤圆聊这封信'));
        await tester.pumpAndSettle();
        expect(find.text('我想去看海'), findsOneWidget);
        expect(find.text('想和他一起去'), findsOneWidget);
        expect(
          (await (await LetterConversation.open('pair', 'letter1'))!.history())!
              .length,
          2,
        );
      }, () => client);
    });
  }

  test('深聊仅同一登录、关系和信件可见，换号后旧会话也不能继续读写', () async {
    await login('a');
    final thread = (await LetterConversation.open('pair', 'private'))!;
    expect(thread.readyToChat, isTrue);
    await thread.send('只留在这封信', clientRequestId: 'r1');
    expect(thread.readyToChat, isFalse);
    expect((await thread.send('只留在这封信', clientRequestId: 'r1'))!.length, 1);
    await expectLater(
      thread.send('替换', clientRequestId: 'r1'),
      throwsStateError,
    );
    expect((await thread.history())!.length, 1);
    expect(
      await (await LetterConversation.open('pair', 'other'))!.history(),
      isEmpty,
    );
    expect(
      await (await LetterConversation.open('another', 'private'))!.history(),
      isEmpty,
    );
    expect(await LetterConversation.open('', 'private'), isNull);
    await login('b');
    expect(await thread.history(), isNull);
    expect(await thread.send('不能写入', clientRequestId: 'r2'), isNull);
    expect(
      await (await LetterConversation.open('pair', 'private'))!.history(),
      isEmpty,
    );
    await login('a');
    expect(await thread.history(), isNull);
  });
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lome/pages/coread_shelf_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/services/coread_api.dart';
import 'package:lome/services/coread_service.dart';
import 'package:lome/utils/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response reply(Object? data, {int code = 0}) => http.Response.bytes(
  utf8.encode(jsonEncode({'code': code, 'message': '测试', 'data': data})),
  200,
);

Future<void> login([String viewer = 'a']) async {
  SharedPreferences.setMockInitialValues({
    AppConstants.tokenKey: 'test-token',
    AppConstants.userKey: jsonEncode({
      'userId': viewer,
      'partnerId': viewer == 'a' ? 'b' : 'a',
      'isBound': true,
    }),
  });
  await AuthService.init();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(login);
  testWidgets('正式书架通过模拟 HTTP 建书、保存本人笔记和标记读完', (tester) async {
    Map<String, dynamic>? book;
    var finishes = 0;
    var notes = 0;
    final client = MockClient((req) async {
      switch (req.url.path) {
        case '/api/v1/coread/books':
          return reply({
            'books': [if (book != null) book],
          });
        case '/api/v1/coread/book/create':
          book = {
            ...jsonDecode(req.body) as Map<String, dynamic>,
            'bookId': 'b7',
            'status': 'reading',
          };
          return reply({'bookId': 'b7'});
        case '/api/v1/coread/sync':
          return reply({
            'items': [],
            'nextCursor': 'c1',
            'hasMore': false,
            'partnerLastAnchor': null,
            if (!req.url.queryParameters.containsKey('since')) 'myNotes': [],
          });
        case '/api/v1/coread/note/create':
          notes++;
          return reply({'noteId': 'n1'});
        case '/api/v1/coread/finish':
          finishes++;
          book!['status'] = 'finished';
          return reply({'myFinished': true, 'bothFinished': true});
        case '/api/v1/coread/circle/sync':
          return reply({
            'myFinished': true,
            'bothFinished': true,
            'date': '2026-12-24',
            'items': [
              {
                'role': 'agent',
                'authorName': '汤圆',
                'messageId': 'opening',
                'content': '最喜欢哪一段？',
                'fallback': true,
                'createdAt': '2026-12-24T10:00:00+08:00',
              },
            ],
            'nextCursor': '1',
            'hasMore': false,
          });
        default:
          fail('未预期的请求 ${req.url.path}');
      }
    });
    Future<void> open(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: CoreadBookshelfPage()));
      await tester.pumpAndSettle();
      expect(find.text('这里还没有书'), findsOneWidget);
      await open('加书');
      await tester.enterText(find.byType(TextField).first, '云上的信');
      await tester.enterText(find.byType(TextField).last, '这一天，云很低。');
      await open('加入书架');
      await open('云上的信');
      await open('私有笔记');
      await tester.enterText(find.byType(TextField), '记下这一天');
      await open('保存笔记');
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('仅自己 · 记下这一天'), findsOneWidget);
      expect(notes, 1);
      await open('读完了');
      await open('确认读完');
      expect(finishes, 1);
      expect(find.text('最喜欢哪一段？'), findsOneWidget);
      expect(find.text('读书会 · 云上的信'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('云上的信'), findsOneWidget);
      await open('在读');
      expect(find.text('这里还没有书'), findsOneWidget);
    }, () => client);
  });
  test('八个共读请求与召唤按契约传参、解析中文和可选字段，拒绝伪造问答', () async {
    final seen = <String>[];
    final client = MockClient((req) async {
      expect(req.headers['Authorization'], 'Bearer test-token');
      final path = req.url.path.replaceFirst(
        RegExp(r'^/api/v1/(coread/)?'),
        '',
      );
      seen.add(path);
      final get = path == 'books' || path == 'sync' || path == 'circle/sync';
      expect(req.method, get ? 'GET' : 'POST');
      final payload = get ? req.url.queryParameters : jsonDecode(req.body);
      for (final k in ['userId', 'partnerId', 'authorId', 'ownerId']) {
        expect(payload.containsKey(k), isFalse);
      }
      switch (path) {
        case 'books':
          return reply({
            'books': [
              {
                'bookId': 'b7',
                'title': '灯塔',
                'author': '林岚',
                'source': 'txt',
                'status': 'reading',
                'lastAnchor': 'b7:0:1',
                'chapters': [
                  {
                    'title': '灯',
                    'paragraphs': ['甲', '乙'],
                  },
                ],
              },
            ],
          });
        case 'book/create':
          expect(payload, {
            'title': '灯塔',
            'author': '林岚',
            'source': 'txt',
            'chapters': [
              {
                'title': '灯',
                'paragraphs': ['甲', '乙'],
              },
            ],
            'clientRequestId': 'key',
          });
          return reply({'bookId': 'b7'});
        case 'annotation/create':
          expect(payload, {
            'bookId': 'b7',
            'anchorId': 'b7:0:1',
            'content': '共读',
            'clientRequestId': 'c',
          });
          return reply({'annotationId': 'c1'});
        case 'note/create':
          expect(payload, {
            'bookId': 'b7',
            'anchorId': 'b7:0:1',
            'content': '私密',
            'clientRequestId': 'n',
            'tags': [],
          });
          return reply({'noteId': 'n1'});
        case 'sync':
          final first = !payload.containsKey('since');
          expect(payload, {'bookId': 'b7', if (!first) 'since': 'a+/= &?'});
          return reply({
            'items': [
              if (first)
                {
                  'annotationId': 'q',
                  'bookId': 'b7',
                  'authorId': 'b',
                  'authorName': '小屿',
                  'anchorId': 'b7:0:0',
                  'kind': 'agent_question',
                  'summonId': 's',
                  'content': jsonEncode({
                    'turns': [
                      {'q': '哪里', 'a': '这里'},
                    ],
                  }),
                  'createdAt': '2026-12-22T18:00:00+08:00',
                },
            ],
            'nextCursor': first ? 'a+/= &?' : 'next',
            'hasMore': first,
            'partnerLastAnchor': 'b7:0:0',
            if (first)
              'myNotes': [
                for (final owner in ['a', 'b'])
                  {
                    'ownerId': owner,
                    'noteId': 'n1',
                    'anchorId': 'b7:0:1',
                    'content': '私密',
                    'tags': ['书'],
                    'createdAt': '2026-12-22T18:00:00+08:00',
                  },
              ],
          });
        case 'finish':
          expect(payload, {'bookId': 'b7'});
          return reply({'myFinished': true, 'bothFinished': true});
        case 'agent/invoke':
          expect(payload, {
            'bookId': 'b7',
            'mode': 'coread',
            'anchorId': 'b7:0:1',
            'passage': '乙',
            'question': '哪里',
            'trigger': 'inline',
            'clientRequestId': 'key2',
            'summonId': 's2',
          });
          return reply({
            'summonId': 's2',
            'turns': [
              {'q': '哪里', 'a': '这里'},
            ],
            'fallback': false,
          });
        case 'circle/message':
          expect(payload, {
            'bookId': 'b7',
            'date': '2026-12-24',
            'content': '看海',
            'clientRequestId': 'm',
          });
          return reply({'messageId': 'msg'});
        case 'circle/sync':
          expect(payload, {
            'bookId': 'b7',
            'date': '2026-12-24',
            'since': 'b +/=',
          });
          return reply({
            'myFinished': true,
            'bothFinished': true,
            'date': '2026-12-24',
            'items': [
              {
                'role': 'agent',
                'authorName': '汤圆',
                'messageId': 'reply',
                'content': '好',
                'replyTo': 'msg',
                'createdAt': '2026-12-24T10:00:00+08:00',
              },
            ],
            'hasMore': false,
            'nextCursor': 'c2',
          });
        default:
          fail('未声明的共读请求');
      }
    });
    final api = await CoreadApi.current(client: client);
    final book = (await api.books()).single;
    expect(book.title, '灯塔');
    expect(api.lastAnchor('b7'), 'b7:0:1');
    expect(
      await api.create(
        book.title,
        book.author,
        book.chapters,
        fromTxt: true,
        requestId: 'key',
      ),
      'b7',
    );
    expect(await api.write('b7', 'b7:0:1', EntryKind.comment, '共读', 'c'), 'c1');
    expect(await api.write('b7', 'b7:0:1', EntryKind.note, '私密', 'n'), 'n1');
    expect(
      () => api.write('b7', 'b7:0:1', EntryKind.question, '伪造', 'q'),
      throwsArgumentError,
    );
    final page = await api.sync('b7', null, 'b7:0:1');
    expect(page.items.single.turns.single.a, '这里');
    expect(page.myNotes.single.tags, ['书']);
    expect(page.myNotes.single.createdAt, isNotNull);
    expect((await api.sync('b7', page.nextCursor, 'b7:0:1')).myNotes, isEmpty);
    expect(
      (await api.ask(
        'b7',
        'b7:0:1',
        '乙',
        '哪里',
        'key2',
        summonId: 's2',
      )).turns.single.a,
      '这里',
    );
    expect((await api.finish('b7')).bothFinished, isTrue);
    expect(await api.sendCircle('b7', '看海', 'm', date: '2026-12-24'), 'msg');
    expect(
      (await api.circleSync(
        'b7',
        'b +/=',
        date: '2026-12-24',
      )).items.single.replyTo,
      'msg',
    );
    expect(seen, [
      'books',
      'book/create',
      'annotation/create',
      'note/create',
      'sync',
      'sync',
      'agent/invoke',
      'finish',
      'circle/message',
      'circle/sync',
    ]);
  });
  test('HTTP 200 也检查业务码，换号后旧实例拒绝请求，双方配色稳定', () async {
    var count = 0;
    final client = MockClient((req) async {
      count++;
      return reply(null, code: 13205);
    });
    final api = await CoreadApi.current(client: client);
    await expectLater(
      api.sync('b', 'stale', 'b:0:0'),
      throwsA(isA<CoreadException>().having((e) => e.code, 'code', 13205)),
    );
    await login('b');
    expect((await CoreadApi.current()).firstAuthorId, api.firstAuthorId);
    await expectLater(api.books(), throwsA(isA<CoreadException>()));
    expect(count, 1);
  });
  test('没有登录凭证时不发请求', () async {
    SharedPreferences.setMockInitialValues({});
    await expectLater(
      CoreadApi.current(),
      throwsA(isA<CoreadException>().having((e) => e.code, 'code', 4001)),
    );
  });
  test('同步等待可返回空游标，拒绝串日与伪造的开场', () async {
    var waiting = true;
    final api = await CoreadApi.current(
      client: MockClient(
        (req) async => reply({
          'myFinished': true,
          'bothFinished': !waiting,
          'date': waiting ? null : '2026-12-24',
          'nextCursor': waiting ? null : 'c',
          'hasMore': false,
          'items': [
            if (!waiting)
              {
                'messageId': '1',
                'role': 'user',
                'authorName': '甲',
                'authorId': 'a',
                'content': '假开场',
                'createdAt': '2026-12-24T10:00:00+08:00',
              },
          ],
        }),
      ),
    );
    final page = await api.circleSync('b7', null);
    expect(page.finish, (myFinished: true, bothFinished: false));
    expect(page.nextCursor, isNull);
    waiting = false;
    await expectLater(
      api.circleSync('b7', null, date: '2026-12-25'),
      throwsFormatException,
    );
    await expectLater(
      api.circleSync('b7', null, date: '2026-12-24'),
      throwsFormatException,
    );
  });
}

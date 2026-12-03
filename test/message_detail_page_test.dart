import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lome/models/message_model.dart';
import 'package:lome/pages/message_board_page.dart';
import 'package:lome/pages/message_detail_page.dart';
import 'package:lome/services/auth_service.dart';
import 'package:lome/services/message_service.dart';
import 'package:lome/utils/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    const fonts = [
      'NotoSans-Regular.ttf',
      'NotoSans-Medium.ttf',
      'NotoSans-SemiBold.ttf',
    ];
    final manifest = const StandardMessageCodec().encodeMessage({
      for (final font in fonts)
        font: [
          {'asset': font},
        ],
    });
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (data) async {
      final name = Uri.decodeComponent(
        utf8.decode(
          data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        ),
      );
      if (name == 'AssetManifest.bin') return manifest;
      if (fonts.contains(name)) return ByteData(0);
      final file = File(name);
      return file.existsSync()
          ? ByteData.sublistView(file.readAsBytesSync())
          : null;
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
  });

  final cached = Message(
    id: 'note-1',
    authorId: 'sender',
    authorName: '发送方',
    content: '列表中的旧正文',
    isRead: false,
    createTime: 1796054400000,
  );
  Future<List<Message>> open(
    WidgetTester tester,
    Map<String, dynamic> response,
  ) async {
    final changed = <Message>[];
    final requests = <Uri>[];
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      requests.add(request.url);
      return http.Response(
        jsonEncode(response),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: MessageDetailPage(
            message: cached,
            isMine: false,
            onMessageChanged: changed.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }, () => client);
    expect(requests.map((uri) => uri.path), ['/api/v1/messages/detail']);
    expect(requests.single.queryParameters, {'messageId': cached.id});
    return changed;
  }

  for (final read in [false, null, true]) {
    testWidgets('接收方打开留言详情，服务端已读回执为 $read', (tester) async {
      final detail = {
        'id': cached.id,
        'authorId': cached.authorId,
        'authorName': cached.authorName,
        'createTime': cached.createTime,
        'content': '发送方更新后的正文',
        'reply': {
          'content': '收到留言',
          'authorId': 'recipient',
          'authorName': '接收方',
        },
        if (read != null) 'isRead': read,
      };
      final changed = await open(tester, {'code': 0, 'data': detail});
      expect(find.text('留言打开失败，请重试'), findsNothing);
      expect(find.text('发送方更新后的正文'), findsOneWidget);
      expect(find.text('收到留言'), findsOneWidget);
      expect(find.text(read == true ? '已读' : '已拆封'), findsOneWidget);
      expect(changed.single.id, cached.id);
      expect(changed.single.isRead, read == true);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test('拆封记录按阅读账号和留言版本区分，换图片签名后保留', () async {
    final prefs = await SharedPreferences.getInstance();
    Future<OpenedMessageHistory> historyFor(String reader) async {
      await prefs.setString(
        AppConstants.userKey,
        jsonEncode({'userId': reader}),
      );
      return OpenedMessageHistory.load();
    }

    const photo = 'https://example.test/files/flower.jpg';
    final note = cached.copyWith(images: ['$photo?sign=old']);
    await (await historyFor('reader-a')).remember(note, 10);
    final sameAccount = await historyFor('reader-a');
    expect(
      sameAccount.contains(note.copyWith(images: ['$photo?sign=new']), null),
      isTrue,
    );
    expect(sameAccount.contains(note, 11), isFalse);
    expect(
      sameAccount.contains(
        note.copyWith(images: ['https://example.test/files/seashell.jpg']),
        null,
      ),
      isFalse,
    );
    expect((await historyFor('reader-b')).contains(note, 10), isFalse);
  });

  for (final receipt in [false, null]) {
    testWidgets('拆过的留言在返回和重进后保持展开（详情回执 $receipt）', (tester) async {
      final first = {...cached.toJson(), 'content': '第一条留言'};
      final second = {
        ...cached.toJson(),
        'id': 'note-2',
        '_id': 'note-2',
        'content': '第二条留言',
      };
      final user = {
        'userId': 'recipient',
        'isBound': true,
        'partnerId': 'sender',
        'partnerNickname': '发送方',
      };
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.userKey, jsonEncode(user));
      await prefs.setString(AppConstants.tokenKey, 'local-test');
      await AuthService.init();

      var denyDetail = true;
      var editTime = cached.createTime;
      final requested = <String>[];
      final client = MockClient((req) async {
        requested.add(req.url.path);
        var code = 0;
        Object? data;
        switch (req.url.path) {
          case '/api/v1/user/me':
            data = user;
          case '/api/v1/messages/list':
            data = {
              'list':
                  req.url.queryParameters['type'] == 'partner'
                      ? [first, second]
                      : [],
              'hasMore': false,
            };
          case '/api/v1/messages/detail':
            expect(req.url.queryParameters['messageId'], cached.id);
            if (denyDetail) {
              code = 4006;
            } else {
              final detail = {...first, 'updateTime': editTime};
              detail.remove('isRead');
              data = {...detail, if (receipt != null) 'isRead': receipt};
            }
          default:
            throw StateError(
              'Unexpected request ${req.method} ${req.url.path}',
            );
        }
        return http.Response(
          jsonEncode({
            'code': code,
            'data': data,
            'message': code == 0 ? 'ok' : '无权查看该留言',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final sealed = find.text('点击拆开留言');
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> enterBoard() async {
        await tester.pumpWidget(const MaterialApp(home: MessageBoardPage()));
        await tester.pumpAndSettle();
        await tap(find.text('发送方的留言'));
      }

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      await http.runWithClient(() async {
        await enterBoard();
        expect(sealed, findsNWidgets(2));
        await tap(sealed.first);
        expect(find.text('无权查看该留言'), findsOneWidget);
        await back();
        expect(sealed, findsNWidgets(2));

        denyDetail = false;
        await tap(sealed.first);
        expect(find.text('第一条留言'), findsOneWidget);
        await back();
        expect(sealed, findsOneWidget);
        expect(find.text('第一条留言'), findsOneWidget);
        expect(find.text('第二条留言'), findsNothing);
        await tap(find.text('我的留言'));
        await tap(find.text('发送方的留言'));
        expect(sealed, findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await enterBoard();
        expect(sealed, findsOneWidget);
        expect(find.text('第一条留言'), findsOneWidget);

        first['content'] = '作者编辑后的第一条留言';
        editTime++;
        await tap(find.text('我的留言'));
        await tap(find.text('发送方的留言'));
        expect(sealed, findsNWidgets(2));
        await tap(sealed.first);
        expect(find.text('作者编辑后的第一条留言'), findsOneWidget);
        await back();
        expect(sealed, findsOneWidget);
        expect(find.text('作者编辑后的第一条留言'), findsOneWidget);
        denyDetail = true;
        await tap(find.text('作者编辑后的第一条留言'));
        expect(find.text('无权查看该留言'), findsOneWidget);
        expect(find.text('作者编辑后的第一条留言'), findsNothing);
        expect(requested, isNot(contains('/api/v1/messages/read')));
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    });
  }

  testWidgets('单条详情只返回已读确认时显示所点击的留言', (tester) async {
    final changed = await open(tester, {
      'code': 0,
      'data': {'isRead': true},
    });
    expect(find.text(cached.content), findsOneWidget);
    expect(find.text('已读'), findsOneWidget);
    expect(changed.single.id, cached.id);
    expect(changed.single.isRead, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('连点详情缩略图后大图保持打开，关闭后返回原留言', (tester) async {
    const photo = 'https://example.test/message.png';
    final image = await tester.runAsync(() => createTestImage(cache: false));
    imageCache.putIfAbsent(
      const NetworkImage(photo),
      () =>
          OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image!))),
    );
    await open(tester, {
      'code': 0,
      'data': {
        ...cached.toJson(),
        'images': [photo],
        'isRead': true,
      },
    });

    final thumbnail = find.image(const NetworkImage(photo));
    final position = tester.getCenter(thumbnail);
    await tester.tapAt(position);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(position);
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(thumbnail, findsOneWidget);
    expect(find.text(cached.content), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final id in [null, 'another-note']) {
    testWidgets('返回空详情或其他留言时保留重试入口（id=$id）', (tester) async {
      final changed = await open(tester, {
        'code': 0,
        'data':
            id == null ? {} : {'id': id, 'isRead': true, 'content': '另一条留言'},
      });
      expect(find.text('重试'), findsOneWidget);
      expect(find.text(cached.content), findsNothing);
      expect(find.text('另一条留言'), findsNothing);
      expect(changed, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('接收方失去访问权限时不展示缓存正文或更新列表', (tester) async {
    final changed = await open(tester, {
      'code': 4006,
      'message': '无权查看该留言',
      'data': null,
    });
    expect(find.text('无权查看该留言'), findsOneWidget);
    expect(find.text(cached.content), findsNothing);
    expect(find.text('回应'), findsNothing);
    expect(changed, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lome/pages/my_letters_page.dart';
import 'package:lome/utils/app_constants.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    // 用测试字体占位，图片仍按页面的真实资源路径加载。
    const fontAssets = [
      'Caveat-Regular.ttf',
      'NotoSans-Regular.ttf',
      'NotoSans-SemiBold.ttf',
      'NotoSans-Bold.ttf',
    ];
    final manifest = const StandardMessageCodec().encodeMessage({
      for (final asset in fontAssets)
        asset: [
          {'asset': asset},
        ],
    });
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (data) async {
      final asset = Uri.decodeComponent(
        utf8.decode(
          data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        ),
      );
      if (asset == 'AssetManifest.bin') return manifest;
      if (fontAssets.contains(asset)) return ByteData(0);
      final file = File(asset);
      return file.existsSync()
          ? ByteData.sublistView(file.readAsBytesSync())
          : null;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
  });

  var sentCount = 0;
  var receivedCount = 0;
  var fails = false;
  final client = MockClient((request) async {
    if (request.url.path == '/api/v1/user/me') {
      return http.Response(
        '{"code":0,"message":"ok","data":{"nickname":"sender","partnerNickname":"recipient"}}',
        200,
      );
    }
    if (request.url.path != '/api/v1/letters/list') {
      return http.Response('{"code":404,"message":"Not found"}', 404);
    }
    if (fails) {
      return http.Response('{"code":500,"message":"Unavailable"}', 500);
    }
    final query = request.url.queryParameters;
    final isSent = query['box'] == 'sent';
    final start = int.tryParse(query['cursor'] ?? '') ?? 0;
    final limit = int.parse(query['limit']!);
    final total = isSent ? sentCount : receivedCount;
    final end = (start + limit).clamp(start, total);
    return http.Response(
      jsonEncode({
        'code': 0,
        'message': 'ok',
        'data': {
          'serverTime': 1796054400000,
          'items': [
            for (var i = start; i < end; i++)
              {
                'letterId': 'letter-$i',
                'letterNo': 'MX $i',
                'direction': isSent ? 'sent' : 'received',
                'stage': 'in_transit',
                'createTime': 1796054400000 + i,
                'arriveTime': 1796140800000,
                'recipientLabel': 'test',
              },
          ],
          'hasMore': end < total,
          'nextCursor': end < total ? '$end' : null,
        },
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });

  Future<void> openLetters(
    WidgetTester tester, {
    required int count,
    bool fail = false,
    bool receivedOnly = false,
  }) async {
    sentCount = receivedOnly ? 0 : count;
    receivedCount = receivedOnly ? count : 0;
    fails = fail;
    SharedPreferences.setMockInitialValues({AppConstants.tokenKey: 'test'});
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(home: MyLettersPage(receivedOnly: receivedOnly)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }, () => client);
  }

  testWidgets('十封信保留逐封进度标记', (tester) async {
    await openLetters(tester, count: 10);
    expect(find.text('第 1 / 10 封'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('窄屏使用组件库页头和翻页控件，首末封限制翻页', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openLetters(tester, count: 11);

    final header = find.byType(AppPageHeader);
    expect(header, findsOneWidget);
    expect(tester.widget<AppPageHeader>(header).showDivider, isTrue);
    expect(find.text('我的信件').hitTestable(), findsOneWidget);

    final progress = find.byType(LinearProgressIndicator);
    final previous = find.widgetWithText(AppButton, '上一封');
    final next = find.widgetWithText(AppButton, '下一封');
    expect(
      find.ancestor(of: progress, matching: find.byType(AppCard)),
      findsOneWidget,
    );
    await tester.ensureVisible(progress);
    await tester.pump();
    expect(
      tester.getRect(previous).right,
      lessThanOrEqualTo(tester.getRect(progress).left),
    );
    expect(
      tester.getRect(progress).right,
      lessThanOrEqualTo(tester.getRect(next).left),
    );
    expect(tester.widget<AppButton>(previous).onPressed, isNull);
    expect(
      tester.widget<LinearProgressIndicator>(progress).value,
      closeTo(1 / 11, 0.001),
    );

    for (var page = 1; page < 11; page++) {
      await tester.tap(next);
      await tester.pump();
    }
    expect(find.text('第 11 / 11 封'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(progress).value, 1);
    expect(tester.widget<AppButton>(next).onPressed, isNull);

    await tester.tap(previous);
    await tester.pump();
    expect(find.text('第 10 / 11 封'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('收到的在途信可通过组件库按钮收起快照', (tester) async {
    await openLetters(tester, count: 1, receivedOnly: true);
    await tester.tap(find.text('轻点查看快照'));
    await tester.pumpAndSettle();

    final close = find.widgetWithText(AppButton, '收起来');
    expect(close.hitTestable(), findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(close, findsNothing);
    expect(find.text('收到的信').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('五十一封信跨过接口分页仍显示总数', (tester) async {
    await openLetters(tester, count: 51);
    expect(find.text('第 1 / 51 封'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('加载失败后可重试并显示空态', (tester) async {
    await openLetters(tester, count: 0, fail: true);
    expect(find.text('信件加载失败，请稍后重试'), findsOneWidget);

    fails = false;
    await http.runWithClient(() async {
      await tester.tap(find.text('重试'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }, () => client);
    expect(find.text('还没有信件'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

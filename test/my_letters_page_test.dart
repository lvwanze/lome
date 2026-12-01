import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lome/pages/my_letters_page.dart';
import 'package:lome/utils/app_constants.dart';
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
    final total = isSent ? sentCount : 0;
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
                'direction': 'sent',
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
  }) async {
    sentCount = count;
    fails = fail;
    SharedPreferences.setMockInitialValues({AppConstants.tokenKey: 'test'});
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: MyLettersPage()));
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

  testWidgets('十一封信有固定宽度进度且能翻到末封', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openLetters(tester, count: 11);
    final progress = find.byType(LinearProgressIndicator);
    expect(progress, findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(progress).value,
      closeTo(1 / 11, 0.001),
    );

    for (var page = 1; page < 11; page++) {
      await tester.tap(find.text('下一封'));
      await tester.pump();
    }
    expect(find.text('第 11 / 11 封'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(progress).value, 1);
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

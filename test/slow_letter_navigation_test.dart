import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lome/pages/slow_letter_editor_page.dart';
import 'package:lome/pages/slow_letter_open_page.dart';
import 'package:lome/utils/app_constants.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({AppConstants.tokenKey: 'test'});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('窄屏写信页使用标准页头，返回后能重新打开草稿', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final client = MockClient((request) async {
      expect(request.url.path, '/api/v1/user/me');
      return _apiResponse({'nickname': '写信人'});
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed:
                        () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => const SlowLetterEditorPage(),
                          ),
                        ),
                    child: const Text('打开写信页'),
                  ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开写信页'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppPageHeader, '写慢信'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 邮票占位符已移除，外观选择从信纸开始。
      expect(find.text('邮票'), findsNothing);
      final paperOption = find.text('信纸');
      await tester.ensureVisible(paperOption);
      await tester.pumpAndSettle();
      await tester.tap(paperOption);
      await tester.pumpAndSettle();
      expect(find.text('选择信纸'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      final letterTitle = find.byType(TextField).first;
      await tester.ensureVisible(letterTitle);
      await tester.enterText(letterTitle, '留在草稿里的标题');
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      await tester.pumpAndSettle();
      expect(find.text('打开写信页').hitTestable(), findsOneWidget);

      await tester.tap(find.text('打开写信页'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        '留在草稿里的标题',
      );
    }, () => client);
  });

  testWidgets('矮屏拆信时页头和信封分别可见，打开后发送一次阅读回执', (tester) async {
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var receipts = 0;
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/api/v1/letters/content':
          return _apiResponse({
            'title': '拆信测试',
            'content': '这是一封用来测试的信。',
            'viewToken': 'fake-view-token',
          });
        case '/api/v1/letters/read':
          receipts++;
          return _apiResponse({});
      }
      fail('出现额外的接口调用 ${request.url.path}');
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SlowLetterOpenPage(letterId: 'letter-test', letterNo: 'MX 01'),
        ),
      );
      final header = find.widgetWithText(AppPageHeader, '拆信');
      final seal = find.bySemanticsLabel('拆开信封');
      expect(
        tester.getRect(seal).top,
        greaterThan(tester.getRect(header).bottom),
      );
      await tester.tap(seal);
      await tester.pumpAndSettle();
      expect(find.text('拆信测试'), findsOneWidget);
      expect(receipts, 1);
      expect(tester.takeException(), isNull);
    }, () => client);
  });

  testWidgets('信纸选择结果在开信页按 appearance 渲染对应信纸 SVG', (tester) async {
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const cases = <String, String>{
      'paper_default_v1': 'assets/letter/paper/信纸白.svg',
      'paper_rose_v1': 'assets/letter/paper/信纸棕.svg',
      'paper_sky_v1': 'assets/letter/paper/信纸绿.svg',
      'paper_mint_v1': 'assets/letter/paper/信纸蓝.svg',
    };
    for (final entry in cases.entries) {
      final client = MockClient((request) async {
        switch (request.url.path) {
          case '/api/v1/letters/content':
            return _apiResponse({
              'title': '信纸检验',
              'content': '这是一封用来检验信纸的信。',
              'viewToken': 'fake-view-token',
            });
          case '/api/v1/letters/read':
            return _apiResponse({});
        }
        fail('出现额外的接口调用 ${request.url.path}');
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: SlowLetterOpenPage(
              key: ValueKey(entry.key),
              letterId: 'letter-paper-test',
              letterNo: 'MX 01',
              appearance: {
                'stampId': 'stamp_default_v1',
                'paperId': entry.key,
                'sealId': 'seal_default_v1',
                'envelopeId': 'envelope_default_v1',
              },
            ),
          ),
        );
        await tester.tap(find.bySemanticsLabel('拆开信封'));
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is SvgPicture &&
                widget.bytesLoader is SvgAssetLoader &&
                (widget.bytesLoader as SvgAssetLoader).assetName == entry.value,
          ),
          findsOneWidget,
          reason: '${entry.key} 应渲染 ${entry.value}',
        );
        expect(tester.takeException(), isNull);
      }, () => client);
    }
  });
}

http.Response _apiResponse(Map<String, Object?> data) {
  return http.Response(
    jsonEncode({'code': 0, 'message': 'ok', 'data': data}),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

import 'dart:convert';

import 'package:flutter/material.dart';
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

      final stampOption = find.text('邮票');
      await tester.ensureVisible(stampOption);
      await tester.pumpAndSettle();
      await tester.tap(stampOption);
      await tester.pumpAndSettle();
      expect(find.text('选择邮票'), findsOneWidget);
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
      final seal = find.text('to (你)');
      expect(
        tester.getRect(seal).top,
        greaterThan(tester.getRect(header).bottom),
      );
      await tester.tap(seal);
      await tester.pumpAndSettle();
      expect(find.text('拆信测试').hitTestable(), findsOneWidget);
      expect(receipts, 1);
      expect(tester.takeException(), isNull);
    }, () => client);
  });
}

http.Response _apiResponse(Map<String, Object?> data) {
  return http.Response(
    jsonEncode({'code': 0, 'message': 'ok', 'data': data}),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

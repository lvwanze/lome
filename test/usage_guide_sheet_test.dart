import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lome/pages/slow_message_home_page.dart';
import 'package:lome/utils/app_constants.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/app_card.dart';
import 'package:lome/widgets/app_page_header.dart';
import 'package:lome/widgets/usage_guide_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('小屏幕可滚动阅读说明并关闭弹层', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () => showUsageGuide(context, '使用说明', [
                        for (var i = 1; i <= 8; i++)
                          (title: '步骤 $i', body: '在方便的时候打开信件，阅读对方寄来的内容。'),
                      ]),
                  child: const Text('查看帮助'),
                ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('查看帮助'));
    await tester.pumpAndSettle();
    expect(find.text('使用说明'), findsOneWidget);
    expect(find.text('步骤 1').hitTestable(), findsOneWidget);

    final closeButton = find.text('关闭');
    await tester.scrollUntilVisible(closeButton, 180);
    expect(find.text('步骤 8').hitTestable(), findsOneWidget);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    expect(find.text('使用说明'), findsNothing);
    expect(find.text('查看帮助').hitTestable(), findsOneWidget);
  });

  testWidgets('窄屏慢信主页保留标准分隔条，可从说明卡打开和关闭使用说明', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 480)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({AppConstants.tokenKey: 'test'});

    final client = MockClient((request) async {
      final data = switch (request.url.path) {
        AppConstants.userInfoEndpoint => {
          'nickname': '我',
          'partnerNickname': '搭档',
        },
        '/api/v1/letters/list' => {'items': [], 'hasMore': false},
        '/api/v1/letters/overview' => {'counts': <String, int>{}},
        _ => throw StateError('意外请求 ${request.url.path}'),
      };
      return http.Response(
        jsonEncode({'code': 0, 'message': 'ok', 'data': data}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: SlowMessageHomePage()));
      await tester.pumpAndSettle();

      final header = find.byType(AppPageHeader);
      expect(header, findsOneWidget);
      expect(tester.widget<AppPageHeader>(header).showDivider, isTrue);
      expect(find.text('慢信').hitTestable(), findsOneWidget);
      expect(find.text('搭档 的信'), findsOneWidget);

      final guideButton = find.widgetWithText(AppButton, '使用说明');
      expect(
        find.ancestor(of: guideButton, matching: find.byType(AppCard)),
        findsOneWidget,
      );
      await tester.tap(guideButton);
      await tester.pumpAndSettle();
      expect(find.text('慢信怎么用').hitTestable(), findsOneWidget);
      expect(find.text('在途信件').hitTestable(), findsOneWidget);

      final closeButton = find.widgetWithText(AppButton, '关闭');
      await tester.ensureVisible(closeButton);
      await tester.pumpAndSettle();
      await tester.tap(closeButton);
      await tester.pumpAndSettle();
      expect(find.text('慢信怎么用'), findsNothing);
      expect(find.text('慢信').hitTestable(), findsOneWidget);
      expect(guideButton.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, () => client);
  });
}

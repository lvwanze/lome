import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lome/widgets/usage_guide_sheet.dart';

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
}
